import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../look.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';

int _n(Object? v) => (v as num? ?? 0).toInt();

/// Отчет қабылдау (Админ, user 2026-12-23): курьерлердің күндік есебі. Сандары админдегі Касса бетімен бірдей (сервер: api/admin.php)
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _day = '';
  bool _wait = false;
  int _ver = Notifier.i.version;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_poll);
  }

  @override
  void dispose() {
    Notifier.i.removeListener(_poll);
    super.dispose();
  }

  void _poll() {
    if (_ver == Notifier.i.version) return;
    _ver = Notifier.i.version;
    _load();
  }

  Future<void> _load() async {
    final day = _day;
    try {
      final d = await Api.i.get('report', {if (day.isNotEmpty) 'day': day});
      if (!mounted || day != _day) return;
      setState(() {
        _d = d;
        _err = null;
        _wait = false;
      });
    } catch (e) {
      if (!mounted || day != _day) return;
      setState(() {
        _err = e;
        _wait = false;
      });
    }
  }

  void _go(String day) {
    setState(() {
      _day = day;
      _wait = true;
    });
    _load();
  }

  Future<void> _open(Map<String, dynamic> c) async {
    final day = '${_d!['day']}';
    final ok = await showSheet<bool>(context, (_) => _Accept(c, day));
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tw('${c['name']}: есеп қабылданды', '${c['name']}: отчёт принят', '${c['name']}: report accepted', '${c['name']}: hisobot qabul qilindi', '${c['name']}: отчет кабыл алынды'))));
    }
    if (ok != null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Отчет', 'Отчёт', 'Report', 'Hisobot', 'Отчет'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: listPad(context), children: [
                DayNav(day: _day.isEmpty ? '${d['day']}' : _day, today: '${d['today']}', onTap: _go),
                const SizedBox(height: 12),
                if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: TextStyle(color: kRed))),
                AnimatedOpacity(
                  opacity: _wait ? .45 : 1,
                  duration: const Duration(milliseconds: 220),
                  child: IgnorePointer(ignoring: _wait, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _body(d))),
                ),
              ]),
            ),
    );
  }

  List<Widget> _body(Map<String, dynamic> d) {
    final l = List<Map<String, dynamic>>.from(d['couriers'] as List);
    if (l.isEmpty) return [EmptyBox(Fal.motorcycle, tw('Бұл күні курьер тапсырысы жоқ', 'В этот день нет заказов у курьеров', 'No courier orders on this day', 'Bu kuni kuryer buyurtmasi yo‘q', 'Бул күнү курьер буйрутмасы жок'))];
    final s = d['sum'] as Map<String, dynamic>;
    final wait = _n(s['wait']);
    Widget part(String t, int v) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: const TextStyle(fontSize: 13, color: Color(0xE6FFFFFF))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(money(v), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white))),
          ]),
        );
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tw('Курьерлерден кассаға', 'От курьеров в кассу', 'From couriers to the cashbox', 'Kuryerlardan kassaga', 'Курьерлерден кассага'), style: const TextStyle(fontSize: 15, color: Color(0xE6FFFFFF))),
          FittedBox(child: Text(money(_n(s['box'])), style: const TextStyle(fontSize: 34, height: 1.2, fontWeight: FontWeight.w600, color: Colors.white))),
          Text(wait > 0 ? tw('$wait курьер әлі есеп тапсырмады', 'Ещё не сдали отчёт: $wait', 'Reports still to accept: $wait', '$wait kuryer hali hisobot topshirmadi', '$wait курьер али отчет тапшыра элек') : tw('Барлық есеп қабылданды', 'Все отчёты приняты', 'All reports are accepted', 'Barcha hisobotlar qabul qilindi', 'Бардык отчет кабыл алынды'),
              style: const TextStyle(fontSize: 14, color: Colors.white)),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [part(tw('Қабылданған нал', 'Принято наличными', 'Accepted cash', 'Qabul qilingan naqd', 'Кабыл алынган нак'), _n(s['cash'])), const SizedBox(width: 12), part(tw('Қабылданған Kaspi', 'Принято Kaspi', 'Accepted Kaspi', 'Qabul qilingan Kaspi', 'Кабыл алынган Kaspi'), _n(s['kaspi']))]),
        ]),
      ),
      for (final c in l) Padding(padding: const EdgeInsets.only(top: 10), child: _courier(c)),
    ];
  }

  Widget _courier(Map<String, dynamic> c) {
    final box = _n(c['box']), saved = c['saved'] == true, now = c['now'] != null;
    final (String t, Color clr) = now
        ? (tw('Тапсырыс өзгерді', 'Заказы изменились', 'Orders changed', 'Buyurtma o‘zgardi', 'Буйрутма өзгөрдү'), kAmber)
        : saved
            ? (tw('Қабылданды', 'Принят', 'Accepted', 'Qabul qilindi', 'Кабыл алынды'), kGreenT)
            : (tw('Күтіп тұр', 'Ожидает', 'Waiting', 'Kutmoqda', 'Күтүп турат'), kText2);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(c),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${c['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
              const SizedBox(width: 8),
              Tag(t, clr),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Text(
                    [
                      tw('${c['n']} тапсырыс', 'Заказов: ${c['n']}', 'Orders: ${c['n']}', '${c['n']} buyurtma', '${c['n']} буйрутма'),
                      if (_n(c['open']) > 0) tw('${c['open']} әлі бітпеді', 'не закрыто: ${c['open']}', 'still open: ${c['open']}', '${c['open']} hali tugamadi', '${c['open']} али бүтө элек'),
                    ].join(' · '),
                    style: TextStyle(fontSize: 14, color: kMuted)),
              ),
              const SizedBox(width: 8),
              Text(money(box), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: box < 0 ? kRed : null)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Бір курьердің есебі: не жинады, өзіне қанша қалады, кассаға қанша тапсырады
class _Accept extends StatefulWidget {
  final Map<String, dynamic> c;
  final String day;
  const _Accept(this.c, this.day);

  @override
  State<_Accept> createState() => _AcceptState();
}

class _AcceptState extends State<_Accept> {
  late final _cash = TextEditingController(text: _n(widget.c['cash']) > 0 ? '${_n(widget.c['cash'])}' : '');
  bool _busy = false;
  String? _err;

  Map<String, dynamic> get c => widget.c;

  @override
  void dispose() {
    _cash.dispose();
    super.dispose();
  }

  Future<void> _save(int n, int box, int cash) async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Api.i.post('report_save', {'id': c['id'], 'day': widget.day, 'n': n, 'box': box, 'cash': cash});
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      if ('$e' == 'changed') {
        // Сандар ескірді: тізім жаңарып, Админ жаңа санын көріп барып қабылдайды
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
        return Navigator.pop(context, false);
      }
      setState(() {
        _err = errText(e);
        _busy = false;
      });
    }
  }

  Widget _row(String a, String b, {bool strong = false, bool sub = false, Color? color}) => Padding(
        padding: EdgeInsets.fromLTRB(sub ? 14 : 0, sub ? 2 : 7, 0, sub ? 2 : 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(a, style: TextStyle(fontSize: sub ? 13 : 15, fontWeight: strong ? FontWeight.w600 : null, color: strong ? null : (sub ? kMuted : kText2)))),
          const SizedBox(width: 12),
          Text(b, style: TextStyle(fontSize: strong ? 20 : (sub ? 13 : 15), fontWeight: sub ? null : FontWeight.w600, color: color ?? (sub ? kMuted : null))),
        ]),
      );

  Widget _note(String s) => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: kWarnBg, borderRadius: BorderRadius.circular(12)),
        child: Text(s, style: TextStyle(fontSize: 14, height: 1.35, color: kWarn)),
      );

  @override
  Widget build(BuildContext context) {
    final saved = c['saved'] == true, now = c['now'] as Map?;
    final box = _n(now?['box'] ?? c['box']), n = _n(now?['n'] ?? c['n']);
    final can = c['can'] == true;
    final cash = saved ? _n(c['cash']) : (int.tryParse(_cash.text) ?? 0);
    final big = !saved && cash > (box > 0 ? box : 0);
    return SheetBox(title: '${c['name']}', children: [
      _row(tw('Тапсырыс саны', 'Количество заказов', 'Orders', 'Buyurtmalar soni', 'Буйрутма саны'), '${c['n']}'),
      _row(tw('Жалпы сома', 'Общая сумма', 'Total', 'Umumiy summa', 'Жалпы сумма'), money(_n(c['total']))),
      if (_n(c['pre']) > 0) _row(tw('Алдын ала төленген', 'Предоплата', 'Prepaid', 'Oldindan to‘langan', 'Алдын ала төлөнгөн'), money(_n(c['pre']))),
      _row(tw('Курьер клиенттерден алды', 'Курьер получил от клиентов', 'Courier collected', 'Kuryer mijozlardan oldi', 'Курьер кардарлардан алды'), money(_n(c['got']))),
      if (_n(c['c_cash']) > 0) _row(tw('қолма-қол', 'наличными', 'in cash', 'naqd', 'накталай'), money(_n(c['c_cash'])), sub: true),
      if (_n(c['c_kaspi']) > 0) _row('Kaspi', money(_n(c['c_kaspi'])), sub: true),
      _row(tw('Курьердің ақысы', 'Оплата курьеру', 'Courier pay', 'Kuryer haqi', 'Курьердин акысы'), '− ${money(_n(c['salary']))}'),
      Divider(height: 18, color: kLine),
      if (now != null) ...[
        _row(tw('Қабылданғаны', 'Было принято', 'Accepted before', 'Qabul qilingani', 'Кабыл алынганы'), money(_n(c['box']))),
        _row(tw('Қазір кассаға', 'Сейчас в кассу', 'Now to the cashbox', 'Hozir kassaga', 'Азыр кассага'), money(box), strong: true, color: box < 0 ? kRed : kGreenInk),
      ] else
        _row(box < 0 ? tw('Курьерге береміз', 'Отдать курьеру', 'We owe the courier', 'Kuryerga beramiz', 'Курьерге беребиз') : tw('Кассаға тапсырады', 'Сдаёт в кассу', 'To the cashbox', 'Kassaga topshiradi', 'Кассага тапшырат'), money(box.abs()), strong: true, color: box < 0 ? kRed : kGreenInk),
      if (saved) ...[
        _row(tw('Қолма-қол тапсырды', 'Сдал наличными', 'Handed in cash', 'Naqd topshirdi', 'Накталай тапшырды'), money(cash)),
        _row(tw('Kaspi-мен', 'Через Kaspi', 'By Kaspi', 'Kaspi orqali', 'Kaspi менен'), money(box - cash)),
        const SizedBox(height: 6),
        Text(
            [
              '${c['by']}'.isEmpty ? tw('Өзі сақталды', 'Сохранён автоматически', 'Saved automatically', 'Avtomatik saqlandi', 'Өзү сакталды') : tw('Қабылдады: ${c['by']}', 'Принял: ${c['by']}', 'Accepted by: ${c['by']}', 'Qabul qildi: ${c['by']}', 'Кабыл алды: ${c['by']}'),
              dayWd(DateTime.fromMillisecondsSinceEpoch(_n(c['at']) * 1000)),
              hm(_n(c['at'])),
            ].join(' · '),
            style: TextStyle(fontSize: 13, color: kMuted)),
      ] else if (can && box > 0) ...[
        const SizedBox(height: 10),
        TextField(
          controller: _cash,
          keyboardType: TextInputType.number,
          inputFormatters: [digits, LengthLimitingTextInputFormatter(9)],
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          decoration: InputDecoration(labelText: tw('Қолма-қол тапсырғаны, ₸', 'Сдал наличными, ₸', 'Handed in cash, ₸', 'Naqd topshirgani, ₸', 'Накталай тапшырганы, ₸'), hintText: '0', floatingLabelBehavior: FloatingLabelBehavior.always),
        ),
        const SizedBox(height: 8),
        Row(children: [
          for (final (i, x) in [(tw('Бәрі қолма-қол', 'Всё наличными', 'All in cash', 'Hammasi naqd', 'Баары накталай'), box), (tw('Бәрі Kaspi', 'Всё Kaspi', 'All by Kaspi', 'Hammasi Kaspi', 'Баары Kaspi'), 0)].indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => setState(() => _cash.text = '${x.$2}'),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(x.$1)),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 6),
        big ? Text(errText(ApiError('cash')), style: TextStyle(color: kRed)) : _row(tw('Kaspi-мен тапсырады', 'Сдаёт через Kaspi', 'By Kaspi', 'Kaspi orqali topshiradi', 'Kaspi менен тапшырат'), money(box - cash)),
      ],
      if (_n(c['open']) > 0 && (can || !saved))
        _note(tw('${c['open']} тапсырыс әлі аяқталмаған, бірақ осы есепке кіріп тұр.', 'Не закрыто заказов: ${c['open']}. Они уже входят в этот отчёт.', 'Orders not finished yet: ${c['open']}. They are included in this report.', '${c['open']} buyurtma hali tugamagan, lekin shu hisobotga kirgan.', '${c['open']} буйрутма али бүтө элек, бирок ушул отчетко кирип турат.')),
      if (now != null) _note(tw('Қабылдағаннан кейін тапсырыстар өзгерді. Қайта қабылдасаңыз, қолма-қолы бұрынғысы қалады, айырмасы Kaspi-ге жазылады.', 'После приёма заказы изменились. При повторном приёме наличные останутся прежними, разница запишется в Kaspi.', 'Orders changed after acceptance. If you accept again, cash stays the same and the difference goes to Kaspi.', 'Qabul qilingandan keyin buyurtmalar o‘zgardi. Qayta qabul qilsangiz, naqd summa o‘zgarmaydi, farqi Kaspiga yoziladi.', 'Кабыл алгандан кийин буйрутмалар өзгөрдү. Кайра кабыл алсаңыз, накталайы мурункудай калат, айырмасы Kaspi’ге жазылат.')),
      if (saved && !can) Padding(padding: const EdgeInsets.only(top: 6), child: Text(tw('Қате болса, директор сайттан қайта ашады.', 'Если есть ошибка, директор откроет отчёт на сайте.', 'If something is wrong, the director can reopen it on the website.', 'Xato bo‘lsa, direktor saytdan qayta ochadi.', 'Ката болсо, директор сайттан кайра ачат.'), style: TextStyle(fontSize: 13, color: kMuted))),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, style: TextStyle(color: kRed))),
      if (can) ...[
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: _busy || big ? null : () => _save(n, box, cash),
          child: Text(saved ? tw('Қайта қабылдау', 'Принять заново', 'Accept again', 'Qayta qabul qilish', 'Кайра кабыл алуу') : tw('Есепті қабылдау', 'Принять отчёт', 'Accept report', 'Hisobotni qabul qilish', 'Отчетту кабыл алуу'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ],
    ]);
  }
}
