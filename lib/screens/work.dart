import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../native.dart';
import '../shift.dart';
import '../shift_actions.dart';
import '../t.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';

/// Смена ішінде неге шықты: кілттері сервердегі att::WHY
final whyList = <(String, IconData, String Function())>[
  ('smoke', Icons.smoking_rooms, () => tw('Темекі', 'Курить')),
  ('shop', Icons.shopping_basket_outlined, () => tw('Дүкен', 'Магазин')),
  ('food', Icons.restaurant, () => tw('Тамақ', 'Обед')),
  ('work', Icons.work_outline, () => tw('Жұмыспен', 'По работе')),
  ('other', Icons.more_horiz, () => tw('Басқа', 'Другое')),
];
String whyName(String k) => whyList.where((w) => w.$1 == k).map((w) => w.$3()).firstOrNull ?? '';

/// «Темекі 3 · Дүкен 1»
String whySum(Object? m) => m is! Map
    ? ''
    : [
        for (final w in whyList)
          if ((m[w.$1] as num? ?? 0) > 0) '${w.$3()} ${m[w.$1]}'
      ].join(' · ');

/// Әр беттің жоғарғы оң жағындағы смена белгісі: басса «Жұмыс» ашылады, сол жерде «Кеттім»
class ShiftChip extends StatelessWidget {
  /// Орын тар болса, тек белгіше
  final bool small;
  const ShiftChip({super.key, this.small = false});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Shift.i,
        builder: (_, __) {
          final s = Shift.i;
          if (s.d == null) return const SizedBox.shrink();
          final away = s.shift?['away_now'] == true;
          final c = away ? kAmber : (s.on ? const Color(0xFF08794B) : const Color(0xFF545A56));
          final text = s.on ? (away ? tw('Сыртта', 'Вне зоны') : dur(s.min)) : tw('Бастау', 'Начать');
          return Padding(
            padding: EdgeInsets.only(right: small ? 8 : 16),
            child: Semantics(
              button: true,
              label: tw('Жұмыс: $text', 'Работа: $text'),
              excludeSemantics: true,
              child: Material(
                color: c.withValues(alpha: .11),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    if (s.on) return unawaited(openWork(context));
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    s.skip(false);
                  },
                  child: Container(
                    height: 40,
                    constraints: const BoxConstraints(minWidth: 40),
                    padding: EdgeInsets.symmetric(horizontal: small ? 0 : 12),
                    child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(s.on ? Icons.timer_outlined : Icons.login, size: 19, color: c),
                      if (!small) ...[const SizedBox(width: 6), Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c))],
                    ]),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

Future<void> openWork(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WorkScreen()));

/// «Жұмыс»: Бүгін (смена, шығулар, «Кеттім») және Күндер
class WorkScreen extends StatefulWidget {
  const WorkScreen({super.key});

  @override
  State<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends State<WorkScreen> with ShiftActions {
  int _tab = 0;
  bool _busy = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    Shift.i.load();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _post(String a, Map<String, dynamic> b) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Api.i.post(a, b);
    } catch (e) {
      if (mounted) msg(errText(e));
    }
    await Shift.i.load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _back() => run(() async {
        setStep(tw('Орныңыз тексеріліп жатыр', 'Проверяем место'));
        await Api.i.post('att_back', await Native.locate());
      });

  Future<void> _why(Map<String, dynamic> o) async {
    final w = await showSheet<String>(
      context,
      (ctx) => SheetBox(title: tw('Неге шықтыңыз?', 'Почему выходили?'), children: [
        for (final w in whyList)
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(w.$2, color: kGreen),
              title: Text(w.$3(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              onTap: () => Navigator.pop(ctx, w.$1)),
      ]),
    );
    if (w != null) await _post('att_brk', {'why': w, 'id': o['id']});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Shift.i,
        builder: (_, __) {
          final s = Shift.i;
          return Scaffold(
            appBar: AppBar(title: Text(tw('Жұмыс', 'Работа'), style: const TextStyle(fontWeight: FontWeight.w800))),
            body: s.d == null
                ? Center(child: s.err == null ? const CircularProgressIndicator() : RetryBox(s.err!, s.load))
                : RefreshIndicator(
                    onRefresh: s.load,
                    child: ListView(padding: EdgeInsets.fromLTRB(12, 12, 12, 24 + MediaQuery.paddingOf(context).bottom), children: [
                      SubMenu([(tw('Бүгін', 'Сегодня'), 0), (tw('Күндер', 'Дни'), 0)], _tab, (i) => setState(() => _tab = i)),
                      const SizedBox(height: 12),
                      if (_tab == 0) ..._today() else ..._days(),
                    ]),
                  ),
          );
        },
      );

  List<Widget> _today() {
    final s = Shift.i;
    final sh = s.shift;
    if (sh == null) {
      return [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tw('Смена басталмаған', 'Смена не начата'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  s.skip(false);
                },
                child: Text(tw('Бастау бетіне өту', 'Перейти к началу'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ];
    }
    final away = sh['away_now'] == true;
    final outs = List<Map<String, dynamic>>.from(sh['outs'] as List? ?? []);
    return [
      const ShiftCard(),
      if (s.track) ...[const SizedBox(height: 12), away ? _awayCard(outs) : _goCard()],
      if (outs.isNotEmpty) ...[
        _head(tw('Бүгінгі шығулар', 'Выходы сегодня')),
        Card(
          child: Column(children: [
            for (var i = 0; i < outs.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFEDEFEC)),
              _outRow(outs[outs.length - 1 - i]),
            ],
          ]),
        ),
      ],
    ];
  }

  Widget _head(String s) => Padding(padding: const EdgeInsets.fromLTRB(4, 22, 4, 8), child: Text(s, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)));

  Widget _chips({String on = ''}) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final w in whyList)
          ActionChip(
            avatar: Icon(w.$2, size: 18, color: on == w.$1 ? Colors.white : const Color(0xFF08794B)),
            label: Text(w.$3(), style: TextStyle(fontWeight: FontWeight.w700, color: on == w.$1 ? Colors.white : kInk)),
            backgroundColor: on == w.$1 ? kGreen : const Color(0xFFF1F4F1),
            side: BorderSide.none,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            onPressed: _busy || step != null ? null : () => _post('att_brk', {'why': w.$1}),
          ),
      ]);

  Widget _goCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tw('Шығып келемін', 'Выйду ненадолго'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(tw('Шығар алдында себебін басыңыз', 'Нажмите причину перед выходом'), style: const TextStyle(color: Color(0xFF6B726D))),
            const SizedBox(height: 12),
            _chips(),
          ]),
        ),
      );

  Widget _awayCard(List<Map<String, dynamic>> outs) {
    final o = outs.lastWhere((x) => x['to'] == 0, orElse: () => {'why': '', 'from': 0});
    final from = (o['from'] as num).toInt();
    final m = from == 0 ? 0 : ((Shift.i.d!['now'] as num).toInt() + DateTime.now().difference(Shift.i.at).inSeconds - from) ~/ 60;
    final why = '${o['why']}';
    return Card(
      color: const Color(0xFFFFF5E3),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tw('Сыртта ${dur(m)}', 'Вне зоны ${dur(m)}'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kAmber)),
          Text('${tw('${hm(from)}-ден бері', 'с ${hm(from)}')}${why.isEmpty ? '' : ' · ${whyName(why)}'}', style: const TextStyle(color: kAmber)),
          if (why.isEmpty) ...[
            const SizedBox(height: 12),
            Text(tw('Неге шықтыңыз?', 'Почему вышли?'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            _chips(),
          ],
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: step == null && !_busy ? _back : null,
            child: Text(step ?? tw('Қайттым', 'Вернулся'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }

  Widget _outRow(Map<String, dynamic> o) {
    final a = (o['from'] as num).toInt(), b = (o['to'] as num).toInt();
    final why = '${o['why']}';
    final w = whyList.where((x) => x.$1 == why).firstOrNull;
    return ListTile(
      leading: Icon(w?.$2 ?? Icons.help_outline, color: w == null ? kAmber : const Color(0xFF08794B)),
      title: Text(w?.$3() ?? tw('Себебін таңдаңыз', 'Укажите причину'), style: TextStyle(fontWeight: FontWeight.w700, color: w == null ? kAmber : null)),
      subtitle: Text('${hm(a)} – ${b == 0 ? tw('сыртта', 'вне зоны') : hm(b)}'),
      trailing: b == 0 ? null : Text(dur((b - a) ~/ 60), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      onTap: _busy ? null : () => _why(o),
    );
  }

  List<Widget> _days() {
    final days = List<Map<String, dynamic>>.from(Shift.i.d!['days'] as List);
    if (days.isEmpty) return [SizedBox(height: 280, child: EmptyBox(Icons.calendar_month_outlined, tw('Әзірге белгіленген күн жоқ', 'Отмеченных дней пока нет')))];
    final wd = Api.i.lang == 'ru' ? ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'] : ['Дс', 'Сс', 'Ср', 'Бс', 'Жм', 'Сб', 'Жс'];
    final sum = days.fold<int>(0, (a, r) => a + (r['min'] as num).toInt());
    final n = days.map((r) => r['day']).toSet().length;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            shiftFact(tw('Соңғы 30 күнде', 'За 30 дней'), tw('$n күн', 'Дней: $n')),
            shiftFact(tw('Жұмыс уақыты', 'Отработано'), dur(sum)),
            shiftFact(tw('Орташа күніне', 'В среднем'), dur(sum ~/ n)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Column(children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFEDEFEC)),
            _day(days[i], wd),
          ],
        ]),
      ),
    ];
  }

  Widget _day(Map<String, dynamic> r, List<String> wd) {
    final d = DateTime.parse('${r['day']}');
    final out = (r['out'] as num).toInt();
    final why = whySum(r['why']);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        SizedBox(
          width: 76,
          child: Text('${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} ${wd[d.weekday - 1]}', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${hm((r['in'] as num).toInt())} – ${out > 0 ? hm(out) : (r['miss'] == true ? '?' : tw('жұмыста', 'на работе'))}'),
            if (r['miss'] == true)
              Text(tw('кетуі белгіленбеген', 'уход не отмечен'), style: const TextStyle(color: kRed, fontSize: 13))
            else if ((r['away_n'] as num) > 0)
              Text('${tw('сыртта', 'вне зоны')} ${dur((r['away'] as num).toInt())}${why.isEmpty ? '' : ' · $why'}', style: const TextStyle(color: Color(0xFF6B726D), fontSize: 13)),
          ]),
        ),
        if (r['miss'] != true) Text(dur((r['min'] as num).toInt()), style: const TextStyle(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

Widget shiftFact(String k, String v) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(fontSize: 13, color: Color(0xFF6B726D))),
        const SizedBox(height: 2),
        Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)))),
      ]),
    );

/// Ашық смена: неше сағат жұмыста, шығулары және «Кеттім». «Тағы» мен «Жұмыс» беттерінде осы біреуі
class ShiftCard extends StatefulWidget {
  /// Ақ бетте тұрса («Тағы»), карта ашық жасыл
  final bool soft;
  const ShiftCard({super.key, this.soft = false});

  @override
  State<ShiftCard> createState() => _ShiftCardState();
}

class _ShiftCardState extends State<ShiftCard> with ShiftActions {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _out() async {
    final nav = Navigator.of(context);
    await mark(false);
    if (!Shift.i.on) nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Shift.i, builder: (_, __) => _card());

  Widget _card() {
    final s = Shift.i;
    final sh = s.shift;
    if (sh == null) return const SizedBox.shrink();
    final mins = (sh['away'] as num).toInt();
    return Card(
      color: widget.soft ? const Color(0xFFEFF8F3) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tw('Жұмыста', 'На работе'), style: const TextStyle(color: Color(0xFF6B726D), fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(dur(s.min), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -1, color: Color(0xFF08794B))),
          ),
          const SizedBox(height: 16),
          Row(children: [
            shiftFact(tw('Келдім', 'Пришёл'), hm((sh['in'] as num).toInt())),
            if (s.track) shiftFact(tw('Шықтым', 'Выходил'), tw('${sh['away_n']} рет', '${sh['away_n']} раз')),
            if (s.track) shiftFact(tw('Сыртта', 'Вне зоны'), dur(mins)),
          ]),
          const SizedBox(height: 20),
          if (Native.supported)
            SwipeButton(text: tw('Кеттім', 'Ушёл'), icon: Icons.logout, color: kInk, step: step, onDone: _out)
          else
            Text(tw('Бетпен белгілеу әзірге тек iPhone-да бар', 'Отметка по лицу пока только на iPhone'), style: const TextStyle(color: kAmber, fontWeight: FontWeight.w600)),
          if (s.d!['face'] == 'wait') ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text(tw('Бетіңізді Бастық әлі растаған жоқ', 'Лицо ещё не подтверждено руководителем'), style: const TextStyle(color: kAmber))),
              TextButton(onPressed: step == null ? enroll : null, child: Text(tw('Қайта түсу', 'Переснять'))),
            ]),
          ],
          if (Native.supported && s.watch && (!s.always || !s.precise)) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                  child: Text(
                      s.queue
                          ? tw('Локация толық қосылмаған, қайтқанда кезекке өзіңіз батырмамен тұрасыз', 'Геолокация включена не полностью, в очередь вставайте кнопкой')
                          : tw('Локация толық қосылмаған, Бастыққа «локациясы өшік» деп көрінеді', 'Геолокация включена не полностью, руководитель это видит'),
                      style: const TextStyle(color: kRed))),
              TextButton(onPressed: permit, child: Text(tw('Қосу', 'Включить'))),
            ]),
          ],
        ]),
      ),
    );
  }
}
