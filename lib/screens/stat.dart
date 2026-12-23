import 'package:flutter/material.dart';

import '../look.dart';
import '../api.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';

/// Директордың басты беті: вебтегі Статистика (berik_adm: stats/index.php, есебі ортақ stats/calc.php), түрі де сол
class StatScreen extends StatefulWidget {
  const StatScreen({super.key});

  @override
  State<StatScreen> createState() => _StatScreenState();
}

class _StatScreenState extends State<StatScreen> {
  static const _modes = ['d', 'w', 'm', 'y'];
  Map<String, dynamic>? _d;
  Object? _err;
  int _mode = 0;
  String _day = '';
  bool _busy = false;
  int _ver = -1, _branch = 0;

  /// Графикте көрсетілетін сан: s сомасы, n саны, a орташа чек, o отказ
  String _m = 's';
  int? _col;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_onPoll);
  }

  @override
  void dispose() {
    Notifier.i.removeListener(_onPoll);
    super.dispose();
  }

  void _onPoll() {
    if (_ver != Notifier.i.version && _d?['cur'] == true && !_busy) _load();
  }

  Future<void> _load() async {
    _ver = Notifier.i.version;
    final mode = _mode, day = _day, branch = _branch;
    setState(() => _busy = true);
    try {
      final d = await Api.i.get('stat', {'mode': _modes[mode], if (day.isNotEmpty) 'day': day, if (branch > 0) 'branch': '$branch'});
      // бұл арада басқа кезең таңдалса, ескі жауап керек емес
      if (!mounted || mode != _mode || day != _day || branch != _branch) return;
      setState(() {
        if ('${d['from']}${d['mode']}' != '${_d?['from']}${_d?['mode']}') _col = null;
        _d = d;
        _err = null;
        _busy = false;
      });
    } catch (e) {
      if (mounted && mode == _mode && day == _day && branch == _branch) {
        setState(() {
          _err = e;
          _busy = false;
        });
      }
    }
  }

  void _go(int step) {
    final d = DateTime.parse('${_d!['from']}');
    final n = switch (_mode) {
      0 => DateTime(d.year, d.month, d.day + step),
      1 => DateTime(d.year, d.month, d.day + 7 * step),
      2 => DateTime(d.year, d.month + step),
      _ => DateTime(d.year + step),
    };
    _day = ymd(n);
    _load();
  }

  Future<void> _pick() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.parse('${_d!['from']}'), firstDate: DateTime(2023), lastDate: DateTime.now());
    if (d == null) return;
    _day = ymd(d);
    _load();
  }

  String get _title {
    final f = DateTime.parse('${_d!['from']}');
    final t = DateTime.parse('${_d!['to']}');
    final cur = _d!['cur'] == true;
    switch ('${_d!['mode']}') {
      case 'd':
        return '${dayMonth(f)} ${f.year}${cur ? tw(', бүгін', ', сегодня', ', today', ', bugun', ', бүгүн') : ''}';
      case 'w':
        return '${f.month == t.month ? f.day : dayMonth(f)} – ${dayMonth(t)}${cur ? tw(', осы апта', ', эта неделя', ', this week', ', shu hafta', ', ушул апта') : ''}';
      case 'm':
        return monthYear(f);
      default:
        return tw('${f.year} жыл', '${f.year} год', '${f.year}', '${f.year} yil', '${f.year} жыл');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Статистика', 'Статистика', 'Statistics', 'Statistika', 'Статистика'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: listPad(context, all: 14).copyWith(top: 0), children: [
                SubMenu([(tw('Күн', 'День', 'Day', 'Kun', 'Күн'), 0), (tw('Апта', 'Неделя', 'Week', 'Hafta', 'Апта'), 0), (tw('Ай', 'Месяц', 'Month', 'Oy', 'Ай'), 0), (tw('Жыл', 'Год', 'Year', 'Yil', 'Жыл'), 0)], _mode, (i) {
                  _mode = i;
                  _day = '';
                  _load();
                }),
                const SizedBox(height: 6),
                Panel(
                  pad: const EdgeInsets.all(4),
                  child: Row(children: [
                    _arrow(Far.chevronLeft, tw('Алдыңғы', 'Назад', 'Previous', 'Oldingi', 'Мурунку'), () => _go(-1)),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _pick,
                        child: SizedBox(height: 42, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(_title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))))),
                      ),
                    ),
                    _arrow(Far.chevronRight, tw('Келесі', 'Вперёд', 'Next', 'Keyingi', 'Кийинки'), d['cur'] == true ? null : () => _go(1)),
                  ]),
                ),
                if (_branches(d).length > 1) ...[
                  const SizedBox(height: 6),
                  SubMenu([(tw('Барлығы', 'Все', 'All', 'Hammasi', 'Баары'), 0), for (final b in _branches(d)) ('${b['name']}', 0)], _branch == 0 ? 0 : _branches(d).indexWhere((b) => b['id'] == _branch) + 1, (i) {
                    _branch = i == 0 ? 0 : (_branches(d)[i - 1]['id'] as num).toInt();
                    _load();
                  }),
                ],
                const SizedBox(height: 14),
                if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: TextStyle(color: kRed))),
                AnimatedOpacity(
                  opacity: _busy ? .5 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _cards(d)),
                ),
              ]),
            ),
    );
  }

  static List<Map<String, dynamic>> _maps(Object? l) => [for (final x in (l as List?) ?? const []) Map<String, dynamic>.from(x as Map)];
  static Map<String, dynamic> _full(Map<String, dynamic> d) => Map<String, dynamic>.from((d['full'] as Map?) ?? const {});
  static List<Map<String, dynamic>> _branches(Map<String, dynamic> d) => _maps(_full(d)['branches']);

  Widget _arrow(IconData i, String s, VoidCallback? f) => Semantics(
        button: true,
        label: s,
        child: InkWell(borderRadius: BorderRadius.circular(10), onTap: f, child: SizedBox(width: 42, height: 42, child: Center(child: Ico(i, size: 14, color: f == null ? kFaint : kInk)))),
      );

  String _prev(String v) => switch ('${_d!['mode']}') {
        'd' => tw('өткен күн: $v', 'прошлый день: $v', 'previous day: $v', 'o‘tgan kun: $v', 'өткөн күн: $v'),
        'w' => tw('өткен апта: $v', 'прошлая неделя: $v', 'previous week: $v', 'o‘tgan hafta: $v', 'өткөн апта: $v'),
        'm' => tw('өткен ай: $v', 'прошлый месяц: $v', 'previous month: $v', 'o‘tgan oy: $v', 'өткөн ай: $v'),
        _ => tw('өткен жыл: $v', 'прошлый год: $v', 'previous year: $v', 'o‘tgan yil: $v', 'өткөн жыл: $v'),
      };

  List<Widget> _cards(Map<String, dynamic> d) {
    final p = Map<String, dynamic>.from(d['prev'] as Map), net = d['net'] as Map<String, dynamic>?, full = _full(d);
    num v(Object? x) => x is num ? x : 0;
    final sum = v(d['sum']), future = Map<String, dynamic>.from((full['future'] as Map?) ?? const {}), kept = v(d['kept']);
    const gap = SizedBox(height: 7);
    return [
      _Kpi(
        icon: Fal.wallet,
        title: tw('Жалпы сумма', 'Общая сумма', 'Total amount', 'Umumiy summa', 'Жалпы сумма'),
        value: money(sum),
        delta: _pct(sum, v(p['sum'])),
        sub: d['mode'] == 'd' ? _prev(money(v(p['sum']))) : tw('күніне орташа: ${money(v(d['per_day']))}', 'в среднем за день: ${money(v(d['per_day']))}', 'average per day: ${money(v(d['per_day']))}', 'kuniga o‘rtacha: ${money(v(d['per_day']))}', 'күнүнө орточо: ${money(v(d['per_day']))}'),
        main: true,
        on: _m == 's',
        onTap: () => _metric('s'),
      ),
      gap,
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _Kpi(icon: Fal.receipt, title: tw('Сатылым саны', 'Кол-во продаж', 'Sales', 'Sotuvlar soni', 'Сатуу саны'), value: '${v(d['n'])}', delta: _pct(v(d['n']), v(p['n'])), sub: _prev('${v(p['n'])}'), on: _m == 'n', onTap: () => _metric('n'))),
          const SizedBox(width: 7),
          Expanded(child: _Kpi(icon: Fal.shoppingBasket, title: tw('Орташа чек', 'Средний чек', 'Average check', 'O‘rtacha chek', 'Орточо чек'), value: money(v(d['avg'])), delta: _pct(v(d['avg']), v(p['avg'])), sub: _prev(money(v(p['avg']))), on: _m == 'a', onTap: () => _metric('a'))),
        ]),
      ),
      gap,
      _Kpi(
        icon: Fal.ban,
        title: tw('Отказ', 'Отказы', 'Refused', 'Rad etilgan', 'Баш тартуу'),
        value: '${v(d['off'])}',
        side: '${money(v(d['off_sum']))}${kept > 0 ? tw(' · бізде қалды ${money(kept)}', ' · осталось у нас ${money(kept)}', ' · kept ${money(kept)}', ' · bizda qoldi ${money(kept)}', ' · бизде калды ${money(kept)}') : ''}',
        sub: _prev('${v(p['off'])}'),
        on: _m == 'o',
        onTap: () => _metric('o'),
      ),
      if (net != null) ...[
        const SizedBox(height: 10),
        _Kpi(icon: Fal.syncAlt, title: tw('Айналым', 'Оборот', 'Turnover', 'Aylanma', 'Жүгүртүү'), value: money(v(net['sales'])), delta: _pct(v(net['sales']), v(net['prev_sales'])), sub: _prev(money(v(net['prev_sales'])))),
        gap,
        _Kpi(
          icon: Fal.coins,
          title: tw('Шығын', 'Расходы', 'Expenses', 'Xarajat', 'Чыгым'),
          value: money(v(net['cost'])),
          sub: tw('себес ${money(v(net['cost_p']))}', 'себестоимость ${money(v(net['cost_p']))}', 'cost of goods ${money(v(net['cost_p']))}', 'tannarx ${money(v(net['cost_p']))}', 'өздүк нарк ${money(v(net['cost_p']))}') +
              (net['filled'] == true ? '' : tw(' · басқа шығын ОПиУ-да жазылмаған', ' · другие расходы в ОПиУ не записаны', ' · other expenses are not in the P&L', ' · boshqa xarajatlar ОПиУ’da yozilmagan', ' · башка чыгым ОПиУ’да жазылган эмес')),
        ),
        gap,
        _Kpi(
          icon: Fal.chartLine,
          title: tw('Таза пайда', 'Чистая прибыль', 'Net profit', 'Sof foyda', 'Таза пайда'),
          value: money(v(net['net'])),
          delta: _pct(v(net['net']), v(net['prev_net'])),
          sub: '${tw('маржа', 'маржа', 'margin', 'marja', 'маржа')} ${v(net['pct'])}% · ${_prev(money(v(net['prev_net'])))}',
          color: v(net['net']) < 0 ? kRed : kGreenT,
        ),
      ],
      if (v(future['n']) > 0)
        Container(
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: kNoteBg, borderRadius: BorderRadius.circular(12)),
          child: Text(tw('Алдағы предзаказдар: ${future['n']} заказ, ${money(v(future['s']))}. Олар уақыты келгенде есепке қосылады.', 'Будущие предзаказы: ${future['n']}, ${money(v(future['s']))}. Они войдут в отчёт, когда наступит их время.', 'Upcoming preorders: ${future['n']}, ${money(v(future['s']))}. They will be counted when their time comes.', 'Oldindagi buyurtmalar: ${future['n']}, ${money(v(future['s']))}. Vaqti kelganda hisobga qo‘shiladi.', 'Алдыдагы буйрутмалар: ${future['n']}, ${money(v(future['s']))}. Убактысы келгенде эсепке кошулат.'), style: const TextStyle(fontSize: 14, height: 1.5)),
        ),
      if (d['cur'] == true)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(tw('Салыстыру: өткен кезеңнің осы уақытқа дейінгі бөлігімен.', 'Сравнение: с прошлым периодом до этого же времени.', 'Compared with the previous period up to the same time.', 'Taqqoslash: o‘tgan davrning shu vaqtgacha qismi bilan.', 'Салыштыруу: өткөн мезгилдин ушул убакытка чейинки бөлүгү менен.'), style: TextStyle(fontSize: 12, color: kMuted)),
        ),
      if (full['series'] is List) _chart(d, _maps(full['series']), full['trend'] as Map?),
      _pays(_maps(full['pays'] ?? d['pays']), v(d['delivery'])),
      _bars(tw('Заказ түрлері', 'Типы заказов', 'Order types', 'Buyurtma turlari', 'Буйрутма түрлөрү'), sum, [for (final t in _maps(full['types'] ?? d['types'])) (_typeIcons[t['id']] ?? Fal.receipt, '${t['name']}', v(t['n']), v(t['s']))]),
      if (_branch == 0 && _branches(d).length > 1) _bars(tw('Точкалар', 'Точки', 'Branches', 'Filiallar', 'Филиалдар'), sum, [for (final b in _branches(d)) (Fal.store, '${b['name']}', v(b['n']), v(b['s']))]),
      if ((full['wd'] as List?)?.isNotEmpty == true) _week([for (final x in full['wd'] as List) v(x)]),
      if (full['top'] is List) _top(_maps(full['top'])),
    ];
  }

  static const _typeIcons = {1: Fal.car, 2: Fal.shoppingBag, 3: Fal.motorcycle, 4: Fal.utensils};

  static int? _pct(num a, num b) => b > 0 ? ((a - b) / b * 100).round() : null;

  void _metric(String m) => setState(() => _m = m);

  /// Блоктың басы мен қорабы (вебтегі .st_card)
  Widget _block(String title, Widget child, {String hint = ''}) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (hint.isNotEmpty) Text(hint, style: TextStyle(fontSize: 13, height: 1.5, color: kMuted)),
            const SizedBox(height: 14),
            child,
          ]),
        ),
      );

  /// Бағанның атауы: сағат, күн не ай
  (String, String) _name(Map<String, dynamic> x) {
    final k = '${x['k']}';
    switch ('${_d!['mode']}') {
      case 'd':
        String h(int n) => (n % 24).toString().padLeft(2, '0');
        final n = int.parse(k);
        return (h(n), '${h(n)}:00–${h(n + 1)}:00');
      case 'y':
        final m = monthYear(DateTime.parse('$k-01')).split(' ').first;
        return (m.length > 3 ? m.substring(0, 3) : m, m);
      default:
        final t = DateTime.parse(k);
        return ('${t.day}', '${_d!['mode'] == 'w' ? '${wdFull(t)}, ' : ''}${dayMonth(t)}');
    }
  }

  Widget _chart(Map<String, dynamic> d, List<Map<String, dynamic>> l, Map? trend) {
    num val(Map<String, dynamic> x) => _m == 'a' ? ((x['n'] as num) > 0 ? ((x['s'] as num) / (x['n'] as num)).floor() : 0) : x[_m] as num;
    String fmt(num n) => _m == 's' || _m == 'a' ? money(n) : '$n';
    final max = l.fold<num>(0, (a, x) => val(x) > a ? val(x) : a);
    final best = max > 0 ? l.firstWhere((x) => val(x) == max) : null;
    final pct = (trend?['pct'] as num?) ?? 0, mode = '${d['mode']}';
    final title = switch (mode) {
      'd' => tw('Сағат бойынша', 'По часам', 'By hour', 'Soatlar bo‘yicha', 'Саат боюнча'),
      'y' => tw('Айлар бойынша', 'По месяцам', 'By month', 'Oylar bo‘yicha', 'Айлар боюнча'),
      _ => tw('Күндер бойынша', 'По дням', 'By day', 'Kunlar bo‘yicha', 'Күндөр боюнча'),
    };
    final what = switch (_m) {
      'n' => tw(' · сатылым саны', ' · кол-во продаж', ' · sales', ' · sotuvlar soni', ' · сатуу саны'),
      'a' => tw(' · орташа чек', ' · средний чек', ' · average check', ' · o‘rtacha chek', ' · орточо чек'),
      'o' => tw(' · отказ', ' · отказы', ' · refused', ' · rad etilgan', ' · баш тартуу'),
      _ => '',
    };
    final sel = _col != null && _col! < l.length ? l[_col!] : null;
    return _block(
      '$title$what',
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 176,
          child: Stack(fit: StackFit.expand, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, x) in l.indexed) ...[
                if (i > 0) SizedBox(width: l.length > 14 ? 2 : 4),
                Expanded(
                  child: Semantics(
                    label: '${_name(x).$2}: ${fmt(val(x))}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _col = _col == i ? null : i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: ColoredBox(
                          color: _col == i ? kLine : kPill,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 380),
                              curve: Curves.easeOutCubic,
                              widthFactor: 1,
                              heightFactor: max > 0 ? (val(x) / max).clamp(val(x) > 0 ? .02 : 0, 1).toDouble() : 0,
                              child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: _m == 'o' ? const Color(0xFFE5484D) : (x['on'] == true ? kGreen : Color.lerp(const Color(0xFFBFE6D2), const Color(0xFF1F5A3E), Look.i.k)))),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
            if (trend != null && _m == 's') IgnorePointer(child: CustomPaint(painter: _Trend((trend['y1'] as num) / 100, (trend['y2'] as num) / 100, l.length, kInk.withValues(alpha: .35)))),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [
          for (final (i, x) in l.indexed) ...[
            if (i > 0) SizedBox(width: l.length > 14 ? 2 : 4),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_name(x).$1, maxLines: 1, style: TextStyle(fontSize: l.length > 14 ? 10 : 12, height: 1, fontWeight: FontWeight.w600, color: x['on'] == true ? kGreenT : (x['wk'] == true ? kRed : kMuted))),
              ),
            ),
          ],
        ]),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: sel == null
              ? const SizedBox(width: double.infinity)
              : Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(12)),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${_name(sel).$2}\n', style: const TextStyle(fontWeight: FontWeight.w600)),
                    TextSpan(text: '${money(sel['s'] as num)} · ${sel['n']} ${tw('заказ', 'заказов', 'orders', 'buyurtma', 'буйрутма')} · ${tw('отказ', 'отказов', 'refused', 'rad etilgan', 'баш тартуу')} ${sel['o']}', style: TextStyle(color: kText2)),
                  ]), style: const TextStyle(fontSize: 14, height: 1.45)),
                ),
        ),
      ]),
      hint: [
        if (trend != null && _m == 's')
          pct > 0
              ? tw('Тренд: өсу +$pct%', 'Тренд: рост +$pct%', 'Trend: up +$pct%', 'Trend: o‘sish +$pct%', 'Тренд: өсүү +$pct%')
              : (pct < 0 ? tw('Тренд: төмендеу $pct%', 'Тренд: снижение $pct%', 'Trend: down $pct%', 'Trend: pasayish $pct%', 'Тренд: төмөндөө $pct%') : tw('Тренд: тұрақты', 'Тренд: стабильно', 'Trend: steady', 'Trend: barqaror', 'Тренд: туруктуу')),
        if (best != null)
          _m == 'o'
              ? tw('Ең көп: ${_name(best).$2}, ${fmt(max)}', 'Больше всего: ${_name(best).$2}, ${fmt(max)}', 'Most: ${_name(best).$2}, ${fmt(max)}', 'Eng ko‘p: ${_name(best).$2}, ${fmt(max)}', 'Эң көп: ${_name(best).$2}, ${fmt(max)}')
              : tw('Ең жақсы: ${_name(best).$2}, ${fmt(max)}', 'Лучшее: ${_name(best).$2}, ${fmt(max)}', 'Best: ${_name(best).$2}, ${fmt(max)}', 'Eng yaxshi: ${_name(best).$2}, ${fmt(max)}', 'Эң жакшы: ${_name(best).$2}, ${fmt(max)}'),
      ].join('\n'),
    );
  }

  Widget _pays(List<Map<String, dynamic>> l, num delivery) {
    final all = l.fold<num>(0, (a, x) => a + (x['s'] as num));
    Widget row(Widget lead, String name, String pct, num s, {bool first = false}) => Container(
          padding: EdgeInsets.fromLTRB(0, first ? 0 : 10, 0, 10),
          decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: kLine))),
          child: Row(children: [
            SizedBox(width: 20, child: Align(alignment: Alignment.centerLeft, child: lead)),
            Expanded(child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
            Text(pct, style: TextStyle(fontSize: 13, color: kMuted)),
            const SizedBox(width: 16),
            Text(money(s), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ]),
        );
    return _block(
      tw('Төлем түрлері', 'Типы оплаты', 'Payment types', 'To‘lov turlari', 'Төлөм түрлөрү'),
      Column(children: [
        if (all > 0) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(height: 12, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final x in l) if ((x['s'] as num) > 0) Expanded(flex: ((x['s'] as num) / all * 1000).ceil(), child: ColoredBox(color: hexColor(x['c'])))])),
          ),
          const SizedBox(height: 16),
        ],
        for (final (i, x) in l.indexed) row(Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: hexColor(x['c']))), '${x['name']}', '${all > 0 ? ((x['s'] as num) / all * 100).round() : 0}%', x['s'] as num, first: i == 0),
        row(Ico(Fal.truck, size: 14, color: kMuted), tw('Жеткізу ақысы', 'Плата за доставку', 'Delivery fees', 'Yetkazish haqi', 'Жеткирүү акысы'), '', delivery),
      ]),
    );
  }

  Widget _bars(String title, num all, List<(IconData, String, num, num)> l) => _block(
        title,
        Column(children: [for (final (i, x) in l.indexed) _bar(i, Ico(x.$1, size: 15, color: kMuted), x.$2, '${qtyFmt(x.$3)} ${tw('шт', 'шт', 'pcs', 'dona', 'даана')}', x.$4, all > 0 ? x.$4 / all : 0)]),
      );

  Widget _bar(int i, Widget? lead, String name, String mid, num s, num part, {Color color = kGreen}) => Container(
        padding: EdgeInsets.fromLTRB(0, i == 0 ? 0 : 10, 0, 10),
        decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: kLine))),
        child: Column(children: [
          Row(children: [
            if (lead != null) ...[lead, const SizedBox(width: 10)],
            Expanded(child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
            const SizedBox(width: 8),
            Text(mid, style: TextStyle(fontSize: 13, color: kMuted)),
            const SizedBox(width: 16),
            Text(money(s), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: part.clamp(0, 1).toDouble(), minHeight: 6, color: color, backgroundColor: kPill)),
        ]),
      );

  Widget _week(List<num> l) {
    final max = l.fold<num>(1, (a, x) => x > a ? x : a);
    return _block(
      tw('Апта күндері', 'Дни недели', 'Days of the week', 'Hafta kunlari', 'Апта күндөрү'),
      Column(children: [for (final (i, x) in l.indexed) _bar(i, null, wdFull(DateTime(2024, 1, i + 1)), '', x, x / max, color: const Color(0xFF9FD9BB))]),
      hint: tw('күніне орташа сумма', 'в среднем за день', 'average per day', 'kuniga o‘rtacha', 'күнүнө орточо'),
    );
  }

  Widget _top(List<Map<String, dynamic>> l) {
    final max = l.isEmpty ? 1 : (l.first['s'] as num).clamp(1, double.infinity);
    return _block(
      tw('Ең көп сатылған 10 тағам', '10 самых продаваемых блюд', 'Top 10 dishes', 'Eng ko‘p sotilgan 10 taom', 'Эң көп сатылган 10 тамак'),
      l.isEmpty
          ? Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(tw('Бұл кезеңде сатылым жоқ.', 'За этот период продаж нет.', 'No sales in this period.', 'Bu davrda sotuv yo‘q.', 'Бул мезгилде сатуу жок.'), textAlign: TextAlign.center, style: TextStyle(color: kMuted)))
          : Column(children: [
              for (final (i, x) in l.indexed)
                _bar(
                  i,
                  Container(width: 26, height: 26, decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(8)), child: Center(child: Text('${i + 1}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))),
                  '${x['name']}',
                  '${qtyFmt(x['n'])} ${tw('шт', 'шт', 'pcs', 'dona', 'даана')}',
                  x['s'] as num,
                  (x['s'] as num) / max,
                ),
            ]),
    );
  }
}

/// Тренд сызығы: бірінші бағанның ортасынан соңғысының ортасына
class _Trend extends CustomPainter {
  final num y1, y2;
  final int n;
  final Color color;
  _Trend(this.y1, this.y2, this.n, this.color);

  @override
  void paint(Canvas canvas, Size s) => canvas.drawLine(
      Offset(s.width * .5 / n, s.height * y1),
      Offset(s.width * (n - .5) / n, s.height * y2),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round);

  @override
  bool shouldRepaint(_Trend o) => o.y1 != y1 || o.y2 != y2 || o.n != n || o.color != color;
}

/// Сан карточкасы (вебтегі .st_kpi): белгісі мен атауы, саны, өзгерісі, астында салыстыруы
class _Kpi extends StatelessWidget {
  final IconData icon;
  final String title, value, sub, side;
  final int? delta;
  final bool main, on;
  final Color? color;
  final VoidCallback? onTap;
  const _Kpi({required this.icon, required this.title, required this.value, required this.sub, this.side = '', this.delta, this.main = false, this.on = false, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final soft = main ? const Color(0xD9FFFFFF) : kMuted, p = delta;
    return Panel(
      color: main ? kGreen : null,
      pad: const EdgeInsets.fromLTRB(16, 13, 12, 12),
      ring: on ? const Color(0xFF0C8F59) : null,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Ico(icon, size: 16, color: soft),
          const SizedBox(width: 8),
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: TextStyle(fontSize: 13, height: 1.3, fontWeight: FontWeight.w600, color: soft)))),
        ]),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Text(value, style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w600, color: main ? Colors.white : color)),
            if (side.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 8), child: Text(side, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: soft))),
            if (p != null)
              Container(
                height: 24,
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: main ? const Color(0x33FFFFFF) : (p > 0 ? kGreenBg : (p < 0 ? kRedBg : kPill)), borderRadius: BorderRadius.circular(8)),
                child: Row(children: [
                  Ico(p > 0 ? Far.arrowUp : (p < 0 ? Far.arrowDown : Far.equals), size: 11, color: main ? Colors.white : (p > 0 ? kGreenT : (p < 0 ? kRed : kMuted))),
                  const SizedBox(width: 4),
                  Text('${p.abs()}%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: main ? Colors.white : (p > 0 ? kGreenT : (p < 0 ? kRed : kMuted)))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 7),
        Text(sub, style: TextStyle(fontSize: 12, height: 1.3, color: soft)),
      ]),
    );
  }
}
