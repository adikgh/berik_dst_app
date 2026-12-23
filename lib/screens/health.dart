import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../look.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'tabel.dart';

int _i(Object? v) => (v as num? ?? 0).toInt();
String _d2(Object? s) => '$s'.split('-').reversed.take(2).join('.');

/// Сақина ішіндегі пайыз
class Ring extends StatelessWidget {
  final int? p;
  final double size;
  const Ring(this.p, {super.key, this.size = 104});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: (p ?? 0) / 100),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => CustomPaint(
          painter: _RingPaint(v, p == null ? kFaint : scoreColor(p!), kLine, size / 11),
          child: SizedBox(width: size, height: size, child: Center(child: Text(p == null ? '–' : '${(v * 100).round()}%', style: TextStyle(fontSize: size / 4, fontWeight: FontWeight.w600)))),
        ),
      );
}

class _RingPaint extends CustomPainter {
  final double v, w;
  final Color c, bg;
  _RingPaint(this.v, this.c, this.bg, this.w);
  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(w / 2, w / 2, s.width - w, s.height - w);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = bg);
    if (v > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false, p..color = c);
  }

  @override
  bool shouldRepaint(_RingPaint o) => o.v != v || o.c != c || o.bg != bg;
}

/// Алдыңғы кезеңмен айырмасы: «12% жақсы»
class Diff extends StatelessWidget {
  final int? now, was;
  const Diff(this.now, this.was, {super.key});
  @override
  Widget build(BuildContext context) {
    if (now == null || was == null) return Text(tw('Салыстыратын дерек жоқ', 'Не с чем сравнить', 'Nothing to compare with', 'Taqqoslashga ma’lumot yo‘q', 'Салыштырууга маалымат жок'), style: TextStyle(fontSize: 13, color: kMuted));
    final x = now! - was!;
    if (x == 0) return Text(tw('Алдыңғы кезеңдегідей', 'Как в прошлом периоде', 'Same as the previous period', 'Oldingi davrdagidek', 'Мурунку мезгилдегидей'), style: TextStyle(fontSize: 14, color: kText2));
    final c = x > 0 ? kGreenT : kRed;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Ico(x > 0 ? Far.arrowUp : Far.arrowDown, size: 13, color: c),
      const SizedBox(width: 6),
      Flexible(
          child: Text(x > 0 ? tw('$x% жақсарды', 'лучше на $x%', '$x% better', '$x% yaxshilandi', '$x% жакшырды') : tw('${-x}% төмендеді', 'хуже на ${-x}%', '${-x}% worse', '${-x}% pasaydi', '${-x}% төмөндөдү'),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c))),
    ]);
  }
}

/// Команда бетінің басындағы шағын карта: осы айдың пайызы
class HealthCard extends StatefulWidget {
  const HealthCard({super.key});
  @override
  State<HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends State<HealthCard> {
  Map<String, dynamic>? _d;

  @override
  void initState() {
    super.initState();
    Api.i.get('health', {'gm': 'm'}).then((d) {
      if (mounted) setState(() => _d = d);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final d = _d, p = d?['score'] as int?;
    return Panel(
      pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HealthScreen())),
      child: Row(children: [
        Ring(p, size: 56),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tw('Компания денсаулығы', 'Здоровье компании', 'Company health', 'Kompaniya salomatligi', 'Компаниянын ден соолугу'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            if (d != null) Diff(p, (d['prev'] as Map)['score'] as int?) else Text(tw('Осы ай', 'Этот месяц', 'This month', 'Shu oy', 'Ушул ай'), style: TextStyle(fontSize: 13, color: kMuted)),
          ]),
        ),
        Ico(Far.chevronRight, size: 13, color: kMuted),
      ]),
    );
  }
}

/// Компания денсаулығы: уақытында келу пайызы, алдыңғы кезеңмен салыстыру, ТОП қызметкерлер, бөлімдер (berik_adm: tabel::health)
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});
  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _gm = 'm', _day = '';
  int _tab = 0;
  bool _busy = false, _all = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final k = '$_gm$_day';
    setState(() => _busy = true);
    try {
      final d = await Api.i.get('health', {'gm': _gm, if (_day.isNotEmpty) 'd': _day});
      if (!mounted || k != '$_gm$_day') return;
      setState(() {
        _d = d;
        _err = null;
        _busy = false;
      });
    } catch (e) {
      if (mounted && k == '$_gm$_day') {
        setState(() {
          _err = e;
          _busy = false;
        });
      }
    }
  }

  void _go(int n) {
    final f = DateTime.parse('${_d!['from']}');
    _day = ymd(_gm == 'w' ? DateTime(f.year, f.month, f.day + 7 * n) : DateTime(f.year, f.month + n));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: FittedBox(fit: BoxFit.scaleDown, child: Text(tw('Компания денсаулығы', 'Здоровье компании', 'Company health', 'Kompaniya salomatligi', 'Компаниянын ден соолугу')))),
      body: d == null ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load)) : RefreshIndicator(onRefresh: _load, child: ListView(padding: listPad(context), children: _body(d))),
    );
  }

  List<Widget> _body(Map<String, dynamic> d) {
    final s = d['sum'] as Map<String, dynamic>, ps = (d['prev'] as Map)['sum'] as Map<String, dynamic>;
    final p = d['score'] as int?, was = (d['prev'] as Map)['score'] as int?;
    final people = List<Map<String, dynamic>>.from(d['people'] as List), groups = List<Map<String, dynamic>>.from(d['groups'] as List);
    final no = List<String>.from(d['no_start'] as List? ?? []);
    final from = DateTime.parse('${d['from']}');
    return [
      SubMenu([(tw('Апта', 'Неделя', 'Week', 'Hafta', 'Апта'), 0), (tw('Ай', 'Месяц', 'Month', 'Oy', 'Ай'), 0)], _gm == 'w' ? 0 : 1, (i) {
        _gm = i == 0 ? 'w' : 'm';
        _day = '';
        _load();
      }),
      const SizedBox(height: 10),
      Row(children: [
        IconBtn(Far.chevronLeft, tw('Алдыңғы', 'Назад', 'Previous', 'Oldingi', 'Мурунку'), () => _go(-1), bg: kCard, line: kLine),
        Expanded(child: Text(d['gm'] == 'w' ? '${_d2(d['from'])} – ${_d2(d['to'])}' : monthYear(from), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
        Opacity(opacity: d['cur'] == true ? .35 : 1, child: IconBtn(Far.chevronRight, tw('Келесі', 'Вперёд', 'Next', 'Keyingi', 'Кийинки'), d['cur'] == true ? null : () => _go(1), bg: kCard, line: kLine)),
      ]),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: TextStyle(color: kRed))),
      const SizedBox(height: 12),
      AnimatedOpacity(
        opacity: _busy ? .5 : 1,
        duration: const Duration(milliseconds: 150),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Ring(p),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                          p == null
                              ? tw('Бұл кезеңде белгі жоқ', 'За этот период нет отметок', 'No marks in this period', 'Bu davrda belgi yo‘q', 'Бул мезгилде белги жок')
                              : p >= 85
                                  ? tw('Жақсы', 'Хорошо', 'Good', 'Yaxshi', 'Жакшы')
                                  : p >= 60
                                      ? tw('Орташа', 'Средне', 'Average', 'O‘rtacha', 'Орточо')
                                      : tw('Нашар', 'Плохо', 'Poor', 'Yomon', 'Начар'),
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Diff(p, was),
                      const SizedBox(height: 4),
                      Text('${was == null ? '' : '$was%: '}${_d2(d['pfrom'])} – ${_d2(d['pto'])}', style: TextStyle(fontSize: 13, color: kMuted)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  _num(_i(s['ok']), _i(ps['ok']), tw('уақытында', 'вовремя', 'on time', 'vaqtida', 'убагында'), kGreenT),
                  _num(_i(s['late']), _i(ps['late']), tw('кешікті', 'опозданий', 'late', 'kechikdi', 'кечикти'), kAmber),
                  _num(_i(s['miss']), _i(ps['miss']), tw('келмеді', 'не пришли', 'absent', 'kelmadi', 'келген жок'), kRed),
                ]),
                const SizedBox(height: 12),
                Text(tw('Уақытында келген күн 100%, кешіккен күн 50%, келмеген күн 0% болып саналады. Демалыс есепке кірмейді', 'День вовремя считается за 100%, с опозданием 50%, без выхода 0%. Выходные не считаются', 'A day on time counts as 100%, a late day 50%, an absent day 0%. Days off are not counted', 'Vaqtida kelgan kun 100%, kechikkan kun 50%, kelmagan kun 0% hisoblanadi. Dam olish hisobga kirmaydi',
                        'Убагында келген күн 100%, кечиккен күн 50%, келбеген күн 0% болуп эсептелет. Дем алыш эсепке кирбейт'),
                    style: TextStyle(fontSize: 13, height: 1.35, color: kMuted)),
              ]),
            ),
          ),
          if (no.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kWarnBg, borderRadius: BorderRadius.circular(14)),
              child: Text(
                  tw('Смена басталатын уақыты қойылмаған: ${no.map(roleName).join(', ')}. Оларда кешігу саналмайды. Уақытын админкадағы Келу-кету бетінің Баптауында қойыңыз', 'Не указано начало смены: ${no.map(roleName).join(', ')}. Опоздания у них не считаются. Укажите время в настройках страницы «Приход-уход» в админке',
                      'Shift start is not set for: ${no.map(roleName).join(', ')}. Their lateness is not counted. Set the time in the settings of the attendance page on the admin site', 'Smena boshlanish vaqti qo‘yilmagan: ${no.map(roleName).join(', ')}. Ularda kechikish hisoblanmaydi. Vaqtni admin paneldagi Kelish-ketish sozlamalarida qo‘ying',
                      'Сменанын башталышы коюлган эмес: ${no.map(roleName).join(', ')}. Аларда кечигүү эсептелбейт. Убактысын админкадагы Келүү-кетүү бетинин жөндөөсүнөн коюңуз'),
                  style: TextStyle(fontSize: 14, height: 1.35, color: kWarn)),
            ),
          ],
          const SizedBox(height: 12),
          _bars(List<Map<String, dynamic>>.from(d['days'] as List)),
          const SizedBox(height: 14),
          SubMenu([(tw('Қызметкерлер', 'Сотрудники', 'Staff', 'Xodimlar', 'Кызматкерлер'), 0), (tw('Бөлімдер', 'Отделы', 'Departments', 'Bo‘limlar', 'Бөлүмдөр'), 0)], _tab, (i) => setState(() => _tab = i)),
          const SizedBox(height: 12),
          if (people.isEmpty) EmptyBox(Fal.users, tw('Белгіленген күн жоқ', 'Нет отмеченных дней', 'No marked days', 'Belgilangan kun yo‘q', 'Белгиленген күн жок')) else if (_tab == 0) ..._top(people) else _groups(groups),
        ]),
      ),
    ];
  }

  Widget _num(int v, int was, String k, Color c) => Expanded(
        child: Column(children: [
          Text('$v', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w600, color: v > 0 ? c : null)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(k, style: TextStyle(fontSize: 13, color: kText2))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(tw('бұрын $was', 'было $was', 'was $was', 'oldin $was', 'мурун $was'), style: TextStyle(fontSize: 12, color: kMuted))),
        ]),
      );

  /// Күн сайынғы пайызы
  Widget _bars(List<Map<String, dynamic>> l) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tw('Күн сайын', 'По дням', 'Daily', 'Kunma-kun', 'Күн сайын'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            SizedBox(
              height: 84,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final x in l)
                  Expanded(
                    child: Semantics(
                      label: '${_d2(x['d'])}: ${x['p'] ?? '–'}%',
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 34),
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          height: x['p'] == null ? 3 : 8 + 76 * _i(x['p']) / 100,
                          decoration: BoxDecoration(color: x['p'] == null ? kLine : scoreColor(_i(x['p'])), borderRadius: const BorderRadius.vertical(top: Radius.circular(5))),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 6),
            if (l.isNotEmpty) Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(_d2(l.first['d']), style: TextStyle(fontSize: 12, color: kMuted)), if (l.length > 1) Text(_d2(l.last['d']), style: TextStyle(fontSize: 12, color: kMuted))]),
          ]),
        ),
      );

  String _why(Map<String, dynamic> x) => [
        tw('${_i(x['ok'])} күн уақытында', 'вовремя: ${_i(x['ok'])}', 'on time: ${_i(x['ok'])}', '${_i(x['ok'])} kun vaqtida', '${_i(x['ok'])} күн убагында'),
        if (_i(x['late']) > 0) tw('${_i(x['late'])} кешікті (${dur(_i(x['late_min']))})', 'опозданий: ${_i(x['late'])} (${dur(_i(x['late_min']))})', 'late: ${_i(x['late'])} (${dur(_i(x['late_min']))})', '${_i(x['late'])} kechikdi (${dur(_i(x['late_min']))})', '${_i(x['late'])} кечикти (${dur(_i(x['late_min']))})'),
        if (_i(x['miss']) > 0) tw('${_i(x['miss'])} келмеді', 'не был: ${_i(x['miss'])}', 'absent: ${_i(x['miss'])}', '${_i(x['miss'])} kelmadi', '${_i(x['miss'])} келген жок'),
      ].join(', ');

  void _open(Map<String, dynamic> x) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonScreen(id: _i(x['id']), name: '${x['name']}')));

  /// Алғашқы үшеуі тұғырда, қалғаны тізіммен
  List<Widget> _top(List<Map<String, dynamic>> l) {
    final show = _all ? l : l.take(10).toList();
    Widget pod(int i) {
      if (i >= l.length) return const Expanded(child: SizedBox());
      final x = l[i];
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _open(x),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Avatar('${x['name']}', size: i == 0 ? 60 : 48),
            const SizedBox(height: 6),
            Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            Text(roleName(x['role']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: kMuted)),
            const SizedBox(height: 6),
            Container(
              height: const [74.0, 56.0, 44.0][i],
              decoration: BoxDecoration(color: i == 0 ? kGreen : kGreenBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(12))),
              child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${i + 1}', style: TextStyle(fontSize: 18, height: 1.1, fontWeight: FontWeight.w600, color: i == 0 ? Colors.white : kGreenInk)),
                Text('${_i(x['p'])}%', style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w600, color: i == 0 ? Colors.white : kGreenInk)),
              ])),
            ),
          ]),
        ),
      );
    }

    return [
      if (l.length >= 3)
        Card(
          clipBehavior: Clip.antiAlias,
          child: Padding(padding: const EdgeInsets.fromLTRB(12, 16, 12, 0), child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [pod(1), const SizedBox(width: 8), pod(0), const SizedBox(width: 8), pod(2)])),
        ),
      if (l.length >= 3) const SizedBox(height: 10),
      Card(
        child: Column(children: [
          for (final (i, x) in show.indexed) ...[
            if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: kLine),
            _line('${i + 1}', '${x['name']}', '${roleName(x['role'])} · ${_why(x)}', _i(x['p']), () => _open(x)),
          ],
        ]),
      ),
      if (l.length > show.length) Padding(padding: const EdgeInsets.only(top: 10), child: OutlinedButton(onPressed: () => setState(() => _all = true), child: Text(tw('Бәрін көрсету (${l.length})', 'Показать всех (${l.length})', 'Show all (${l.length})', 'Hammasini ko‘rsatish (${l.length})', 'Баарын көрсөтүү (${l.length})')))),
    ];
  }

  Widget _groups(List<Map<String, dynamic>> l) => Card(
        child: Column(children: [
          for (final (i, x) in l.indexed) ...[
            if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: kLine),
            _line('${i + 1}', roleName(x['name']), '${tw('${_i(x['people'])} адам', 'человек: ${_i(x['people'])}', 'people: ${_i(x['people'])}', '${_i(x['people'])} kishi', '${_i(x['people'])} адам')} · ${_why(x)}', _i(x['p']), null),
          ],
        ]),
      );

  Widget _line(String n, String name, String sub, int p, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          child: Column(children: [
            Row(children: [
              SizedBox(width: 24, child: Text(n, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: kMuted))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(sub, style: TextStyle(fontSize: 13, color: kMuted)),
                ]),
              ),
              const SizedBox(width: 10),
              Text('$p%', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: scoreColor(p))),
            ]),
            const SizedBox(height: 7),
            ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: p / 100, minHeight: 5, color: scoreColor(p), backgroundColor: kLine)),
          ]),
        ),
      );
}
