import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../native.dart';
import '../shift.dart';
import '../shift_actions.dart';
import '../t.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';

/// «Жұмыс»: Бүгін (смена, «Кеттім») және Күндер
class WorkScreen extends StatefulWidget {
  const WorkScreen({super.key});

  @override
  State<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends State<WorkScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    Shift.i.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Shift.i,
        builder: (_, __) {
          final s = Shift.i;
          return Scaffold(
            appBar: AppBar(title: Text(tw('Жұмыс', 'Работа'))),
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
              Text(tw('Смена басталмаған', 'Смена не начата'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  s.skip(false);
                },
                child: Text(tw('Бастау бетіне өту', 'Перейти к началу'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ),
      ];
    }
    return [
      const ShiftCard(),
      if (s.track)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
          child: Text(
              tw('Смена кезінде орыннан шыққан және қайтқан уақыт өзі жазылады, оны директор көреді. «Кеттім» десеңіз тоқтайды.',
                  'Во время смены время выхода с места и возврата записывается само, его видит директор. После «Ушёл» запись останавливается.'),
              style: const TextStyle(fontSize: 13, color: kMuted)),
        ),
    ];
  }

  List<Widget> _days() {
    final days = List<Map<String, dynamic>>.from(Shift.i.d!['days'] as List);
    if (days.isEmpty) return [SizedBox(height: 280, child: EmptyBox(Far.calendarAlt, tw('Әзірге белгіленген күн жоқ', 'Отмеченных дней пока нет')))];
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
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: kLine),
            _day(days[i], wd),
          ],
        ]),
      ),
    ];
  }

  Widget _day(Map<String, dynamic> r, List<String> wd) {
    final d = DateTime.parse('${r['day']}');
    final out = (r['out'] as num).toInt();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        SizedBox(
          width: 76,
          child: Text('${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} ${wd[d.weekday - 1]}', style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${hm((r['in'] as num).toInt())} – ${out > 0 ? hm(out) : (r['miss'] == true ? '?' : tw('жұмыста', 'на работе'))}'),
            if (r['miss'] == true)
              Text(tw('кетуі белгіленбеген', 'уход не отмечен'), style: const TextStyle(color: kRed, fontSize: 13)),
          ]),
        ),
        if (r['miss'] != true) Text(dur((r['min'] as num).toInt()), style: const TextStyle(fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

Widget shiftFact(String k, String v) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(fontSize: 13, color: kMuted)),
        const SizedBox(height: 2),
        Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)))),
      ]),
    );

/// Ашық смена: неше сағат жұмыста, келген уақыты және «Кеттім»
class ShiftCard extends StatefulWidget {
  const ShiftCard({super.key});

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
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tw('Жұмыста', 'На работе'), style: const TextStyle(color: kMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(dur(s.min), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w600, height: 1.1, letterSpacing: -1, color: kGreenInk)),
          ),
          const SizedBox(height: 16),
          Row(children: [shiftFact(tw('Келдім', 'Пришёл'), hm((sh['in'] as num).toInt()))]),
          const SizedBox(height: 20),
          if (Native.supported)
            SwipeButton(text: tw('Кеттім', 'Ушёл'), icon: Far.signOut, color: kInk, step: step, onDone: _out)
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
