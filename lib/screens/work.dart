import 'dart:async';

import 'package:flutter/material.dart';

import '../look.dart';
import '../native.dart';
import '../shift.dart';
import '../shift_actions.dart';
import '../t.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';
import '../widgets/bye.dart';

/// «Жұмыс»: Бүгін (смена, «Кеттім») және Күндер
class WorkScreen extends StatefulWidget {
  /// Бірден «Күндер» ашылсын
  final bool days;
  const WorkScreen({super.key, this.days = false});

  @override
  State<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends State<WorkScreen> {
  late int _tab = widget.days ? 1 : 0;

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
            appBar: AppBar(title: Text(tw('Жұмыс', 'Работа', 'Work', 'Ish', 'Жумуш'))),
            body: s.d == null
                ? Center(child: s.err == null ? const CircularProgressIndicator() : RetryBox(s.err!, s.load))
                : RefreshIndicator(
                    onRefresh: s.load,
                    child: ListView(padding: EdgeInsets.fromLTRB(12, 12, 12, 24 + MediaQuery.paddingOf(context).bottom), children: [
                      SubMenu([(tw('Бүгін', 'Сегодня', 'Today', 'Bugun', 'Бүгүн'), 0), (tw('Күндер', 'Дни', 'Days', 'Kunlar', 'Күндөр'), 0)], _tab, (i) => setState(() => _tab = i)),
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
              Text(tw('Смена басталмаған', 'Смена не начата', 'Shift not started', 'Smena boshlanmagan', 'Смена баштала элек'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  s.skip(false);
                },
                child: Text(tw('Бастау бетіне өту', 'Перейти к началу', 'Go to the start page', 'Boshlash sahifasiga o‘tish', 'Баштоо бетине өтүү'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
                  'Во время смены время выхода с места и возврата записывается само, его видит директор. После «Ушёл» запись останавливается.', 'During the shift, the time you leave the place and come back is recorded by itself and the director sees it. It stops after “I’m leaving”.', 'Smena vaqtida joydan chiqqan va qaytgan vaqt o‘zi yoziladi, uni direktor ko‘radi. «Ketdim» desangiz to‘xtaydi.', 'Смена учурунда орундан чыккан жана кайткан убакыт өзү жазылат, аны директор көрөт. «Кеттим» десеңиз токтойт.'),
              style: TextStyle(fontSize: 13, color: kMuted)),
        ),
    ];
  }

  List<Widget> _days() {
    final days = List<Map<String, dynamic>>.from(Shift.i.d!['days'] as List);
    if (days.isEmpty) return [EmptyBox(Far.calendarAlt, tw('Әзірге белгіленген күн жоқ', 'Отмеченных дней пока нет', 'No marked days yet', 'Hozircha belgilangan kun yo‘q', 'Азырынча белгиленген күн жок'))];
    final sum = days.fold<int>(0, (a, r) => a + (r['min'] as num).toInt());
    final n = days.map((r) => r['day']).toSet().length;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            shiftFact(tw('Соңғы 30 күнде', 'За 30 дней', 'Last 30 days', 'Oxirgi 30 kunda', 'Акыркы 30 күндө'), tw('$n күн', 'Дней: $n', 'Days: $n', '$n kun', '$n күн')),
            shiftFact(tw('Жұмыс уақыты', 'Отработано', 'Time worked', 'Ish vaqti', 'Жумуш убактысы'), dur(sum)),
            shiftFact(tw('Орташа күніне', 'В среднем', 'Daily average', 'Kuniga o‘rtacha', 'Орточо күнүнө'), dur(sum ~/ n)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Column(children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: kLine),
            _day(days[i]),
          ],
        ]),
      ),
    ];
  }

  Widget _day(Map<String, dynamic> r) {
    final d = DateTime.parse('${r['day']}');
    final out = (r['out'] as num).toInt();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        SizedBox(
          width: 76,
          child: Text(dayWd(d), style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${hm((r['in'] as num).toInt())} – ${out > 0 ? hm(out) : (r['miss'] == true ? '?' : tw('жұмыста', 'на работе', 'at work', 'ishda', 'жумушта'))}'),
            if (r['miss'] == true)
              Text(tw('кетуі белгіленбеген', 'уход не отмечен', 'leaving not marked', 'ketishi belgilanmagan', 'кетиши белгиленген эмес'), style: TextStyle(color: kRed, fontSize: 13)),
          ]),
        ),
        if (r['miss'] != true) Text(dur((r['min'] as num).toInt()), style: const TextStyle(fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

Widget shiftFact(String k, String v) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: TextStyle(fontSize: 13, color: kMuted)),
        const SizedBox(height: 2),
        Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)))),
      ]),
    );

/// Ашық смена: неше сағат жұмыста, келген уақыты және «Кеттім»
class ShiftCard extends StatefulWidget {
  /// «Аккаунт» ішіндегі түрі: ықшам жасыл блок, толық бетке өтетін сілтемесі бар
  final VoidCallback? onMore;
  const ShiftCard({super.key, this.onMore});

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
    final came = hm((sh['in'] as num).toInt());
    if (widget.onMore != null) {
      return WorkBox(
        on: true,
        onMore: widget.onMore!,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(dur(s.min), style: TextStyle(fontSize: 34, fontWeight: FontWeight.w600, height: 1.15, letterSpacing: -.6, color: kGreenInk)),
              ),
            ),
            const SizedBox(width: 16),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(tw('Келдім', 'Пришёл', 'Arrived', 'Keldim', 'Келдим'), style: TextStyle(fontSize: 13, color: kText2)),
              Text(came, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            ]),
          ]),
          const SizedBox(height: 14),
          ..._actions(),
        ],
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tw('Жұмыста', 'На работе', 'At work', 'Ishda', 'Жумушта'), style: TextStyle(color: kMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(dur(s.min), style: TextStyle(fontSize: 48, fontWeight: FontWeight.w600, height: 1.1, letterSpacing: -1, color: kGreenInk)),
          ),
          const SizedBox(height: 16),
          Row(children: [shiftFact(tw('Келдім', 'Пришёл', 'Arrived', 'Keldim', 'Келдим'), came)]),
          const SizedBox(height: 20),
          ..._actions(),
        ]),
      ),
    );
  }

  /// «Кеттім» және бет пен локация туралы ескерту
  List<Widget> _actions() {
    final s = Shift.i;
    return [
      if (Native.supported)
        SwipeButton(text: tw('Кеттім', 'Ушёл', 'I’m leaving', 'Ketdim', 'Кеттим'), kind: Bye.mine, step: step, onDone: _out)
      else
        Text(tw('Бетпен белгілеу тек телефондағы программада бар', 'Отметка по лицу есть только в приложении на телефоне', 'Face check-in works only in the phone app', 'Yuz bilan belgilash faqat telefondagi ilovada bor', 'Бет менен белгилөө телефондогу программада гана бар'), style: TextStyle(color: kAmber, fontWeight: FontWeight.w600)),
      if (s.d!['face'] == 'wait') ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(tw('Бетіңізді Бастық әлі растаған жоқ', 'Лицо ещё не подтверждено руководителем', 'The boss has not confirmed your face yet', 'Yuzingizni rahbar hali tasdiqlamagan', 'Бетиңизди жетекчи али ырастай элек'), style: TextStyle(color: kAmber))),
          TextButton(onPressed: step == null ? enroll : null, child: Text(tw('Қайта түсу', 'Переснять', 'Retake', 'Qayta olish', 'Кайра тартуу'))),
        ]),
      ],
      if (Native.supported && s.watch && (!s.always || !s.precise)) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: Text(
                  Native.android && s.precise
                      ? tw('Телефон батареяны үнемдеп, программаны жауып тастауы мүмкін', 'Телефон может закрыть приложение ради экономии батареи', 'The phone may close the app to save battery', 'Telefon batareyani tejab, ilovani yopib qo‘yishi mumkin', 'Телефон батареяны үнөмдөп, программаны жаап салышы мүмкүн')
                      : s.queue
                      ? tw('Локация толық қосылмаған, қайтқанда кезекке өзіңіз батырмамен тұрасыз', 'Геолокация включена не полностью, в очередь вставайте кнопкой', 'Location is not fully on, join the queue with the button when you are back', 'Joylashuv to‘liq yoqilmagan, qaytganda navbatga tugma bilan turasiz', 'Локация толук күйгүзүлгөн эмес, кайтканда кезекке баскыч менен турасыз')
                      : tw('Локация толық қосылмаған, Бастыққа «локациясы өшік» деп көрінеді', 'Геолокация включена не полностью, руководитель это видит', 'Location is not fully on, the boss sees this', 'Joylashuv to‘liq yoqilmagan, rahbar buni ko‘radi', 'Локация толук күйгүзүлгөн эмес, жетекчи муну көрөт'),
                  style: TextStyle(color: kRed))),
          TextButton(onPressed: permit, child: Text(tw('Қосу', 'Включить', 'Turn on', 'Yoqish', 'Күйгүзүү'))),
        ]),
      ],
    ];
  }
}

/// «Аккаунт» бетінің басында ашық тұратын «Жұмыс» блогы (user 2026-12-23: батырма емес, бірден блок болсын)
class WorkBlock extends StatelessWidget {
  final VoidCallback onMore;

  /// Бастау бетіне өту
  final VoidCallback onStart;
  const WorkBlock({super.key, required this.onMore, required this.onStart});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Shift.i,
        builder: (_, __) => Shift.i.on
            ? ShiftCard(onMore: onMore)
            : WorkBox(on: false, onMore: onMore, children: [
                if (Shift.i.d == null)
                  Text(errText(Shift.i.err ?? 'network'), style: TextStyle(color: kText2))
                else
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                    onPressed: onStart,
                    child: Text(tw('Жұмысты бастау', 'Начать работу', 'Start work', 'Ishni boshlash', 'Ишти баштоо'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
              ]),
      );
}

/// Блоктың сырты: күйі сол жақта, толық бетке өту оң жақта
class WorkBox extends StatelessWidget {
  final bool on;
  final VoidCallback onMore;
  final List<Widget> children;
  const WorkBox({super.key, required this.on, required this.onMore, required this.children});

  @override
  Widget build(BuildContext context) => Material(
        color: on ? kGreenBg : kPill,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              button: true,
              child: InkWell(
                onTap: onMore,
                child: SizedBox(
                  height: 44,
                  child: Row(children: [
                    Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? kGreen : kFaint)),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(on ? tw('Жұмыста', 'На работе', 'At work', 'Ishda', 'Жумушта') : tw('Смена басталмаған', 'Смена не начата', 'Shift not started', 'Smena boshlanmagan', 'Смена баштала элек'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                    Text(tw('Күндер', 'Дни', 'Days', 'Kunlar', 'Күндөр'), style: TextStyle(fontSize: 14, color: kText2)),
                    const SizedBox(width: 6),
                    Ico(Far.chevronRight, size: 12, color: kText2),
                  ]),
                ),
              ),
            ),
            ...children,
          ]),
        ),
      );
}
