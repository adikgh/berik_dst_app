import 'package:flutter/material.dart';

import '../look.dart';
import '../api.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'payall.dart';

/// Жалақы: адам тек өзінікін көреді (сервер: api/pay.php). Сандар админдегі Жалақы бетімен бірдей.
/// Курьерде факт бойынша (жеткізгені), қалғандарында смена мен ставкадан.
/// Директор бір жұмысшыны ашса (t: жалақы тізіміндегі id, u: жүйедегі адам, әйтпесе аты), соның беті шығады: Берілді, Аванс, Бонус, Штраф жазады
class PayScreen extends StatefulWidget {
  final int t, u;
  final String name, month;
  const PayScreen({super.key, this.t = 0, this.u = 0, this.name = '', this.month = ''});

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  late String _m = widget.month;
  bool _busy = false;
  bool get _boss => widget.t > 0 || widget.u > 0 || widget.name.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final m = _m;
    setState(() => _busy = true);
    try {
      final d = await Api.i.get(_boss ? 'pay_one' : 'pay', {if (m.isNotEmpty) 'm': m, if (widget.t > 0) 't': '${widget.t}' else if (widget.u > 0) 'u': '${widget.u}' else if (_boss) 'n': widget.name});
      if (!mounted || m != _m) return;
      setState(() {
        _d = d;
        _err = null;
        _busy = false;
      });
    } catch (e) {
      if (mounted && m == _m) {
        setState(() {
          _err = e;
          _busy = false;
        });
      }
    }
  }

  void _go(String m) {
    _m = m;
    _load();
  }

  String _shift(int step) {
    final d = DateTime.parse('${_d!['m']}-01');
    return ymd(DateTime(d.year, d.month + step)).substring(0, 7);
  }

  int _n(Object? v) => (v as num? ?? 0).toInt();

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(widget.name.isNotEmpty ? widget.name : tw('Жалақы', 'Зарплата', 'Salary', 'Ish haqi', 'Айлык'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: listPad(context), children: [
                Row(children: [
                  IconButton(onPressed: () => _go(_shift(-1)), icon: const Ico(Far.chevronLeft), tooltip: tw('Алдыңғы', 'Назад', 'Previous', 'Oldingi', 'Мурунку')),
                  Expanded(child: Text(monthYear(DateTime.parse('${d['m']}-01')), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                  IconButton(onPressed: d['cur'] == true ? null : () => _go(_shift(1)), icon: const Ico(Far.chevronRight), tooltip: tw('Келесі', 'Вперёд', 'Next', 'Keyingi', 'Кийинки')),
                ]),
                const SizedBox(height: 6),
                if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: TextStyle(color: kRed))),
                if (d['linked'] != true)
                  EmptyBox(Fal.wallet, _boss ? tw('Бұл адам жалақы тізімінде жоқ. Админкадағы «Жұмысшылар» бетінде қосыңыз', 'Сотрудника нет в списке зарплаты. Добавьте на странице «Сотрудники» в админке', 'This person is not on the salary list. Add them on the “Staff” page of the admin site', 'Bu odam ish haqi ro‘yxatida yo‘q. Admin panelning «Xodimlar» sahifasida qo‘shing', 'Бул адам айлык тизмесинде жок. Админкадагы «Кызматкерлер» бетинен кошуңуз') : tw('Жалақыңыз әлі қосылмаған. Директорға айтыңыз', 'Ваша зарплата ещё не подключена. Скажите директору', 'Your salary is not connected yet. Tell the director', 'Ish haqingiz hali ulanmagan. Direktorga ayting', 'Айлыгыңыз али кошулган эмес. Директорго айтыңыз'))
                else
                  AnimatedOpacity(opacity: _busy ? .5 : 1, duration: const Duration(milliseconds: 150), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _cards(d))),
              ]),
            ),
    );
  }

  List<Widget> _cards(Map<String, dynamic> d) {
    final s = d['sum'] as Map<String, dynamic>;
    final fact = d['fact'] == true;
    final days = List<Map<String, dynamic>>.from(d['days'] as List);
    final work = days.where((x) => _n(x['v']) > 0).toList();
    final orders = days.fold(0, (a, x) => a + _n(x['n']));
    final bonus = _n(s['bonus']), fine = _n(s['fine']), paid = _n(s['paid']);
    final tiles = [
      if (fact) _kpi(Fal.receipt, tw('Тапсырыс', 'Заказы', 'Orders', 'Buyurtma', 'Буйрутма'), '$orders'),
      _kpi(Fal.calendarCheck, fact ? tw('Жұмыс күні', 'Рабочих дней', 'Days worked', 'Ish kunlari', 'Жумуш күнү') : tw('Смена', 'Смен', 'Shifts', 'Smena', 'Смена'), '${work.length}'),
      if (!fact || bonus > 0) _kpi(Fal.plus, tw('Бонус', 'Бонус', 'Bonus', 'Bonus', 'Бонус'), money(bonus), color: bonus > 0 ? kGreenInk : null),
      if (!fact || fine > 0) _kpi(Fal.ban, tw('Штраф', 'Штраф', 'Fine', 'Jarima', 'Айып'), money(fine), color: fine > 0 ? kRed : null),
      if (!fact || paid > 0) _kpi(Fal.coins, tw('Берілді', 'Выдано', 'Paid out', 'Berildi', 'Берилди'), money(paid)),
    ];
    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tw('Осы айда есептелді', 'Начислено за месяц', 'Earned this month', 'Shu oyda hisoblandi', 'Ушул айда эсептелди'), style: const TextStyle(fontSize: 15, color: Color(0xE6FFFFFF))),
              FittedBox(child: Text(money(_n(s['acc'])), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w600, height: 1.2, color: Colors.white))),
              if (d['cur'] == true) Text(_now(d), style: const TextStyle(fontSize: 14, color: Colors.white)),
            ]),
          ),
          const Ico(Fal.wallet, size: 26, color: Color(0xCCFFFFFF)),
        ]),
      ),
      if (s['bal'] != null) ...[
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tw('Қалдық', 'Остаток', 'Balance', 'Qoldiq', 'Калдык'), style: TextStyle(fontSize: 14, color: kMuted)),
                  Text(_boss ? tw('бүгінге дейін берілетіні', 'к выдаче на сегодня', 'to pay as of today', 'bugungacha beriladi', 'бүгүнкү күнгө берилет') : tw('бүгінге дейін сізге берілетіні', 'к выдаче на сегодня', 'due to you as of today', 'bugungacha sizga beriladi', 'бүгүнкү күнгө сизге берилет'), style: TextStyle(fontSize: 13, color: kMuted)),
                ]),
              ),
              Text(money(_n(s['bal'])), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: _n(s['bal']) < 0 ? kRed : kGreenInk)),
            ]),
          ),
        ),
      ],
      if (_can(d)) ...[
        const SizedBox(height: 10),
        Row(children: [
          for (final (i, k) in const ['p', 'a', 'b', 'f'].indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)), onPressed: () => _add(d, k), child: FittedBox(child: Text(payKind(k))))),
          ],
        ]),
      ],
      for (var i = 0; i < tiles.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [Expanded(child: tiles[i]), const SizedBox(width: 10), Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink())]),
        ),
      if (fact && !_boss)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(tw('Жеткізу ақыңыз кассаға тапсыратын сомадан шегеріледі', 'Оплата за доставку вычитается из суммы, которую вы сдаёте в кассу', 'Your delivery pay is deducted from the cash you hand to the till', 'Yetkazish haqingiz kassaga topshiradigan summadan ayriladi', 'Жеткирүү акыңыз кассага тапшыруучу суммадан кармалат'), style: TextStyle(fontSize: 13, color: kMuted)),
        ),
      if (work.isNotEmpty) ...[const SizedBox(height: 12), _Chart(key: ValueKey(d['m']), month: '${d['m']}', today: '${d['day']}', days: days)],
      const SizedBox(height: 12),
      _months(List<Map<String, dynamic>>.from(d['months'] as List), '${d['m']}'),
      if (days.isNotEmpty) ...[const SizedBox(height: 12), _list(days, List<Map<String, dynamic>>.from(d['notes'] as List))],
    ];
  }

  /// Жалақы тізіміндегі адамға ғана жазылады
  bool _can(Map<String, dynamic> d) => _boss && d['who'] is Map && (_n((d['who'] as Map)['t']) > 0 || _n((d['who'] as Map)['u']) == 0);

  Future<void> _add(Map<String, dynamic> d, String k) async {
    final w = d['who'] as Map;
    final ok = await showSheet<bool>(context, (_) => PayAddSheet(kind: k, t: _n(w['t']), name: '${w['name']}', day: '${d['day']}', bal: d['sum']['bal'] as num?));
    if (ok == true && mounted) await _load();
  }

  Future<void> _del(Map<String, dynamic> o) async {
    final ok = await askSheet(context, title: tw('Жазбаны өшіру керек пе?', 'Удалить запись?', 'Delete this entry?', 'Yozuv o‘chirilsinmi?', 'Жазууну өчүрөсүзбү?'), text: '${payKind('${o['why']}' == 'Аванс' && o['k'] == 'p' ? 'a' : '${o['k']}')} · ${money(_n(o['v']))} · ${dmy('${o['d']}')}', ok: tw('Өшіру', 'Удалить', 'Delete', 'O‘chirish', 'Өчүрүү'), danger: true);
    if (!ok) return;
    try {
      await Api.i.post('pay_del', {'kind': o['k'], 'id': o['id']});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    if (mounted) await _load();
  }

  /// Бүгін қанша болып жатыр
  String _now(Map<String, dynamic> d) {
    if (_boss) return d['today'] != null ? '${tw('Бүгін', 'Сегодня', 'Today', 'Bugun', 'Бүгүн')}: ${money(_n(d['today']))}' : rateText('${d['fmt']}', _n(d['rate']));
    if (d['today'] != null) return '${tw('Бүгін', 'Сегодня', 'Today', 'Bugun', 'Бүгүн')}: ${money(_n(d['today']))}';
    if (d['fact'] == true) return tw('Бүгін әлі жеткізу жоқ', 'Сегодня доставок ещё нет', 'No deliveries yet today', 'Bugun hali yetkazish yo‘q', 'Бүгүн али жеткирүү жок');
    final r = money(_n(d['rate']));
    if (_n(d['rate']) == 0) return tw('Бүгінгі сома әлі жазылмаған', 'Сумма за сегодня ещё не записана', 'Today’s amount is not recorded yet', 'Bugungi summa hali yozilmagan', 'Бүгүнкү сумма али жазыла элек');
    return switch (d['fmt']) {
      'h' => tw('Сағатына $r. Сома «Кеттім» басылғанда жазылады', 'Ставка $r в час. Сумма запишется после «Ушёл»', '$r per hour. The amount is recorded after “I’m leaving”', 'Soatiga $r. Summa «Ketdim» bosilganda yoziladi', 'Саатына $r. Сумма «Кеттим» басылганда жазылат'),
      'w' => tw('Апталық жалақыңыз $r', 'Ваша зарплата в неделю $r', 'Your weekly salary is $r', 'Haftalik ish haqingiz $r', 'Апталык айлыгыңыз $r'),
      'm' => tw('Айлық жалақыңыз $r', 'Ваша зарплата в месяц $r', 'Your monthly salary is $r', 'Oylik ish haqingiz $r', 'Айлык акыңыз $r'),
      _ => tw('Бүгінгі сома әлі жазылмаған, күндік ставкаңыз $r', 'Сумма за сегодня ещё не записана, ваша ставка $r в день', 'Today’s amount is not recorded yet, your daily rate is $r', 'Bugungi summa hali yozilmagan, kunlik stavkangiz $r', 'Бүгүнкү сумма али жазыла элек, күндүк ставкаңыз $r'),
    };
  }

  Widget _kpi(IconData i, String k, String v, {Color? color}) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: kMuted))),
              const SizedBox(width: 6),
              Ico(i, size: 16, color: kGreenH),
            ]),
            const SizedBox(height: 4),
            FittedBox(child: Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: color))),
          ]),
        ),
      );

  Widget _months(List<Map<String, dynamic>> l, String cur) {
    final first = l.indexWhere((x) => _n(x['v']) != 0);
    if (first < 0) return const SizedBox.shrink();
    final rows = l.sublist(first).reversed.toList(); // жұмысқа шыққанға дейінгі бос айлар көрінбейді
    final max = rows.fold(1, (a, x) => _n(x['v']) > a ? _n(x['v']) : a);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tw('Айлар бойынша', 'По месяцам', 'By month', 'Oylar bo‘yicha', 'Айлар боюнча'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          for (final x in rows)
            InkWell(
              onTap: x['m'] == cur ? null : () => _go('${x['m']}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: Text(monthYear(DateTime.parse('${x['m']}-01')), style: TextStyle(fontSize: 15, fontWeight: x['m'] == cur ? FontWeight.w600 : FontWeight.w400))),
                    Text(money(_n(x['v'])), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(value: (_n(x['v']) / max).clamp(0, 1).toDouble(), minHeight: 5, color: kGreen, backgroundColor: kLine),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _list(List<Map<String, dynamic>> days, List<Map<String, dynamic>> notes) => Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 6), child: Text(tw('Күндер', 'По дням', 'By day', 'Kunlar', 'Күндөр'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          for (final x in days) ...[
            Divider(height: 1, indent: 18, endIndent: 18, color: kLine),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(dayWd(DateTime.parse('${x['d']}')), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                  if (_n(x['n']) > 0)
                    Padding(padding: const EdgeInsets.only(right: 12), child: Text(tw('${x['n']} тапсырыс', 'заказов: ${x['n']}', 'orders: ${x['n']}', '${x['n']} buyurtma', '${x['n']} буйрутма'), style: TextStyle(fontSize: 13, color: kMuted)))
                  else if (x['h'] != null)
                    Padding(padding: const EdgeInsets.only(right: 12), child: Text(tw('${qtyFmt(x['h'])} сағ', '${qtyFmt(x['h'])} ч', '${qtyFmt(x['h'])} h', '${qtyFmt(x['h'])} soat', '${qtyFmt(x['h'])} саат'), style: TextStyle(fontSize: 13, color: kMuted))),
                  Text(money(_n(x['v'])), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ]),
                for (final o in notes)
                  if (o['d'] == x['d'])
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Row(children: [
                        Expanded(
                          child: Text(
                              [
                                if (o['k'] == 'p' && o['why'] == 'Аванс') payKind('a') else ...[payKind('${o['k']}'), if ('${o['why']}'.isNotEmpty) '${o['why']}'],
                              ].join(' · '),
                              style: TextStyle(fontSize: 13, color: kMuted)),
                        ),
                        Text('${o['k'] == 'b' ? '+' : (o['k'] == 'f' ? '−' : '')}${money(_n(o['v']))}',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: o['k'] == 'b' ? kGreenInk : (o['k'] == 'f' ? kRed : kText2))),
                        if (_boss) IconButton(tooltip: tw('Өшіру', 'Удалить', 'Delete', 'O‘chirish', 'Өчүрүү'), onPressed: () => _del(o), icon: Ico(Far.trash, size: 15, color: kMuted)),
                      ]),
                    ),
              ]),
            ),
          ],
          const SizedBox(height: 6),
        ]),
      );
}

/// Айдың күн сайынғы динамикасы: бағанды басса не саусақпен жүргізсе, сол күннің сомасы жоғарыда шығады
class _Chart extends StatefulWidget {
  final String month;
  final String today;
  final List<Map<String, dynamic>> days;
  const _Chart({super.key, required this.month, required this.today, required this.days});

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  int? _on;

  @override
  Widget build(BuildContext context) {
    final f = DateTime.parse('${widget.month}-01');
    final len = DateTime(f.year, f.month + 1, 0).day;
    final v = List.filled(len, 0);
    for (final x in widget.days) {
      v[int.parse('${x['d']}'.substring(8)) - 1] = (x['v'] as num).toInt();
    }
    final max = v.fold(1, (a, x) => x > a ? x : a);
    final sel = _on ?? v.lastIndexWhere((x) => x > 0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tw('Күн сайын', 'По дням', 'Daily', 'Kunma-kun', 'Күн сайын'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            Text(dayMonth(DateTime(f.year, f.month, sel + 1)), style: TextStyle(fontSize: 14, color: kMuted)),
            const SizedBox(width: 8),
            Text(money(v[sel]), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: kGreenInk)),
          ]),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (_, box) {
            void at(Offset o) => setState(() => _on = (o.dx / box.maxWidth * len).floor().clamp(0, len - 1));
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => at(d.localPosition),
              onHorizontalDragUpdate: (d) => at(d.localPosition),
              child: SizedBox(
                height: 110,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < len; i++)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        height: v[i] > 0 ? 4 + 106 * v[i] / max : 2,
                        decoration: BoxDecoration(
                          color: v[i] <= 0 ? kLine : (i == sel ? kGreen : kGreen.withValues(alpha: .38)),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ),
                    ),
                ]),
              ),
            );
          }),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final n in [1, 10, 20, len]) Text('$n', style: TextStyle(fontSize: 12, color: kMuted))]),
        ]),
      ),
    );
  }
}
