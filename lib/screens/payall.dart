import 'package:flutter/material.dart';

import '../api.dart';
import '../look.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'pay.dart';
import 'tabel.dart';

int _i(Object? v) => (v as num? ?? 0).toInt();

String payKind(String k) => switch (k) {
      'a' => tw('Аванс', 'Аванс', 'Advance', 'Avans', 'Аванс'),
      'b' => tw('Бонус', 'Бонус', 'Bonus', 'Bonus', 'Бонус'),
      'f' => tw('Штраф', 'Штраф', 'Fine', 'Jarima', 'Айып'),
      _ => tw('Берілді', 'Выдано', 'Paid out', 'Berildi', 'Берилди'),
    };

/// Ставкасы: «Сағатына 1 500 ₸»
String rateText(String fmt, int rate) {
  if (rate <= 0) return tw('Ставкасы қойылмаған', 'Ставка не указана', 'No rate set', 'Stavkasi qo‘yilmagan', 'Ставкасы коюлган эмес');
  final r = money(rate).replaceAll(' ', '\u00A0'); // сома екі жолға бөлінбесін
  return switch (fmt) {
    'h' => tw('Сағатына $r', '$r в час', '$r per hour', 'Soatiga $r', 'Саатына $r'),
    'w' => tw('Аптасына $r', '$r в неделю', '$r per week', 'Haftasiga $r', 'Аптасына $r'),
    'm' => tw('Айына $r', '$r в месяц', '$r per month', 'Oyiga $r', 'Айына $r'),
    _ => tw('Күніне $r', '$r в день', '$r per day', 'Kuniga $r', 'Күнүнө $r'),
  };
}

/// Барлық жұмысшының жалақысы: жалпы сомасы, іздеу, маман бойынша сүзгі. Тек Директорға (berik_adm: api/payall.php)
class PayAllScreen extends StatefulWidget {
  const PayAllScreen({super.key});

  @override
  State<PayAllScreen> createState() => _PayAllScreenState();
}

class _PayAllScreenState extends State<PayAllScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _m = '', _role = '';
  bool _busy = false;
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final m = _m;
    setState(() => _busy = true);
    try {
      final d = await Api.i.get('pay_all', {if (m.isNotEmpty) 'm': m});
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

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Жалақы', 'Зарплата', 'Salaries', 'Ish haqi', 'Айлык'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(onRefresh: _load, child: ListView(padding: listPad(context), children: _body(d))),
    );
  }

  List<Widget> _body(Map<String, dynamic> d) {
    final all = List<Map<String, dynamic>>.from(d['people'] as List);
    final roles = <String>{for (final p in all) if ('${p['role']}'.isNotEmpty) '${p['role']}'}.toList();
    if (!roles.contains(_role)) _role = '';
    final q = _q.text.trim().toLowerCase();
    final l = all.where((p) => (_role.isEmpty || p['role'] == _role) && (q.isEmpty || '${p['name']} ${roleName(p['role'])}'.toLowerCase().contains(q))).toList();
    // Іздеу не сүзгі қосулы болса, қосынды көрініп тұрған адамдардыкі
    final cut = l.length != all.length;
    int sum(String k) => l.fold(0, (a, p) => a + _i(p[k]));
    return [
      MonthNav(
        m: '${d['m']}',
        next: d['cur'] != true,
        onTap: (m) {
          _m = m;
          _load();
        },
      ),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: TextStyle(color: kRed))),
      const SizedBox(height: 12),
      AnimatedOpacity(
        opacity: _busy ? .5 : 1,
        duration: const Duration(milliseconds: 150),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cut ? tw('Таңдалғаны: ${l.length} адам', 'Выбрано: ${l.length}', 'Selected: ${l.length}', 'Tanlangan: ${l.length} kishi', 'Тандалганы: ${l.length} адам') : tw('Барлығы есептелді, ${l.length} адам', 'Всего начислено, сотрудников: ${l.length}', 'Total earned, people: ${l.length}', 'Jami hisoblandi, ${l.length} kishi', 'Баары эсептелди, ${l.length} адам'),
                  style: const TextStyle(fontSize: 15, color: Color(0xE6FFFFFF))),
              FittedBox(child: Text(money(sum('acc')), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w600, height: 1.2, color: Colors.white))),
              const SizedBox(height: 10),
              Row(children: [
                for (final (k, v) in [
                  (tw('Берілді', 'Выдано', 'Paid out', 'Berildi', 'Берилди'), sum('paid')),
                  (tw('Бонус', 'Бонус', 'Bonus', 'Bonus', 'Бонус'), sum('bonus')),
                  (tw('Штраф', 'Штраф', 'Fine', 'Jarima', 'Айып'), sum('fine')),
                ])
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(k, style: const TextStyle(fontSize: 13, color: Color(0xE6FFFFFF))),
                      Padding(padding: const EdgeInsets.only(right: 8), child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(money(v), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)))),
                    ]),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 10),
          Panel(
            pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Expanded(child: Text(tw('Беретін қалдық, бүгінге дейін', 'Остаток к выдаче на сегодня', 'Left to pay as of today', 'Beriladigan qoldiq, bugungacha', 'Бериле турган калдык, бүгүнкү күнгө'), style: TextStyle(fontSize: 14, color: kText2))),
              const SizedBox(width: 10),
              Text(money(sum('bal')), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: sum('bal') < 0 ? kRed : kGreenInk)),
            ]),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _q,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: tw('Жұмысшыны іздеу', 'Поиск сотрудника', 'Search staff', 'Xodimni qidirish', 'Кызматкерди издөө'),
              prefixIcon: const SizedBox(width: 48, child: Center(child: Ico(Far.search, size: 17))),
              suffixIcon: _q.text.isEmpty ? null : IconButton(tooltip: tw('Тазалау', 'Очистить', 'Clear', 'Tozalash', 'Тазалоо'), icon: const Ico(Far.times, size: 16), onPressed: () => setState(_q.clear)),
            ),
          ),
          if (roles.length > 1) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                Pick(tw('Бәрі', 'Все', 'All', 'Hammasi', 'Баары'), _role.isEmpty, () => setState(() => _role = '')),
                for (final r in roles) Padding(padding: const EdgeInsets.only(left: 8), child: Pick(roleName(r), _role == r, () => setState(() => _role = _role == r ? '' : r))),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          if (l.isEmpty)
            EmptyBox(Fal.users, all.isEmpty ? tw('Жалақы тізімінде адам жоқ', 'В списке зарплаты никого нет', 'No one is on the salary list', 'Ish haqi ro‘yxatida odam yo‘q', 'Айлык тизмесинде адам жок') : tw('Ешкім табылмады', 'Никого не найдено', 'No one found', 'Hech kim topilmadi', 'Эч ким табылган жок'))
          else
            Card(
              child: Column(children: [
                for (final (i, p) in l.indexed) ...[if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: kLine), _row(p, '${d['m']}')],
              ]),
            ),
        ]),
      ),
    ];
  }

  Widget _row(Map<String, dynamic> p, String m) {
    final fact = p['fact'] == true, bal = p['bal'];
    final sub = [
      if ('${p['role']}'.isNotEmpty) roleName(p['role']),
      if (p['arh'] == true) tw('архивте', 'в архиве', 'archived', 'arxivda', 'архивде') else if (!fact && '${p['fmt']}'.isNotEmpty) rateText('${p['fmt']}', _i(p['rate'])),
    ].join(' · ');
    final work = [
      if (_i(p['days']) > 0) tw('${_i(p['days'])} күн', 'дней: ${_i(p['days'])}', 'days: ${_i(p['days'])}', '${_i(p['days'])} kun', '${_i(p['days'])} күн'),
      if ((p['hours'] as num? ?? 0) > 0) tw('${qtyFmt(p['hours'])} сағ', '${qtyFmt(p['hours'])} ч', '${qtyFmt(p['hours'])} h', '${qtyFmt(p['hours'])} soat', '${qtyFmt(p['hours'])} саат'),
      if (_i(p['n']) > 0) tw('${_i(p['n'])} тапсырыс', 'заказов: ${_i(p['n'])}', 'orders: ${_i(p['n'])}', '${_i(p['n'])} buyurtma', '${_i(p['n'])} буйрутма'),
    ].join(', ');
    return InkWell(
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PayScreen(t: _i(p['t']), u: _i(p['u']), name: '${p['name']}', month: m)));
        if (mounted) await _load();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 13, color: kMuted)),
              if (work.isNotEmpty) Text(work, style: TextStyle(fontSize: 13, color: kText2)),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(_i(p['acc'])), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (bal != null && _i(bal) != 0) Text('${tw('қалдық', 'остаток', 'balance', 'qoldiq', 'калдык')} ${money(_i(bal))}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _i(bal) < 0 ? kRed : kGreenInk)),
          ]),
          const SizedBox(width: 10),
          Ico(Far.chevronRight, size: 13, color: kMuted),
        ]),
      ),
    );
  }
}

/// Берілді, Аванс, Бонус, Штраф жазу
class PayAddSheet extends StatefulWidget {
  final String kind, name, day;
  final int t;
  final num? bal;
  const PayAddSheet({super.key, required this.kind, required this.t, required this.name, required this.day, this.bal});

  @override
  State<PayAddSheet> createState() => _PayAddSheetState();
}

class _PayAddSheetState extends State<PayAddSheet> {
  final _sum = TextEditingController(), _why = TextEditingController();
  late String _day = widget.day;
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _sum.dispose();
    _why.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Api.i.post('pay_add', {'kind': widget.kind, if (widget.t > 0) 't': widget.t else 'n': widget.name, 'day': _day, 'amount': int.tryParse(_sum.text) ?? 0, 'why': _why.text.trim()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _err = errText(e);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final adj = widget.kind == 'b' || widget.kind == 'f', bal = (widget.bal ?? 0).toInt(), v = int.tryParse(_sum.text) ?? 0;
    return SheetBox(title: '${payKind(widget.kind)}: ${widget.name}', children: [
      TextField(
        controller: _sum,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [digits],
        onChanged: (_) => setState(() {}),
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        decoration: InputDecoration(labelText: tw('Сомасы, ₸', 'Сумма, ₸', 'Amount, ₸', 'Summa, ₸', 'Суммасы, ₸'), helperText: v > 0 ? money(v) : null),
      ),
      if (widget.kind == 'p' && bal > 0) ...[
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: Pick(tw('Қалдықты толық: ${money(bal)}', 'Весь остаток: ${money(bal)}', 'Full balance: ${money(bal)}', 'Qoldiqni to‘liq: ${money(bal)}', 'Калдыкты толук: ${money(bal)}'), v == bal, () => setState(() => _sum.text = '$bal'))),
      ],
      const SizedBox(height: 10),
      if (adj) ...[
        TextField(controller: _why, maxLength: 200, decoration: InputDecoration(labelText: tw('Себебі (міндетті емес)', 'Причина (необязательно)', 'Reason (optional)', 'Sababi (ixtiyoriy)', 'Себеби (милдеттүү эмес)'), counterText: '')),
        const SizedBox(height: 10),
      ],
      OutlinedButton.icon(
        icon: const Ico(Far.calendarAlt, size: 18),
        label: Text(dmy(_day)),
        onPressed: () async {
          final last = DateTime.parse(widget.day);
          final d = await showDatePicker(context: context, initialDate: DateTime.parse(_day), firstDate: DateTime(last.year - 1, last.month), lastDate: last);
          if (d != null) setState(() => _day = ymd(d));
        },
      ),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, style: TextStyle(color: kRed))),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy || v <= 0 ? null : _save, child: Text(tw('Сақтау', 'Сохранить', 'Save', 'Saqlash', 'Сактоо'))),
    ]);
  }
}
