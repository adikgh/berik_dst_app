import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../native.dart';
import '../shift.dart';
import '../shift_actions.dart';
import '../t.dart';
import '../widgets/bubbles.dart';
import '../widgets/fa.dart';
import '../widgets/ui.dart';

/// Кірген соң бірінші шығатын бет: тек жұмысты бастау. Мәзір жоқ, басталған не өткізілген соң қалған беттер ашылады
class StartScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  const StartScreen({super.key, required this.me});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> with ShiftActions {
  Timer? _tick;
  final _bub = GlobalKey<BubblesState>();
  Offset _down = Offset.zero;

  /// Көпіршік мәтіннің артынан өткенде жазу оқылып тұрсын
  static const _shade = [Shadow(color: Color(0x73501008), blurRadius: 10), Shadow(color: Color(0x59501008), blurRadius: 3)];

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Shift.i.d!;
    final n = DateTime.now();
    final start = '${d['start']}';
    final face = '${d['face']}';
    final pl = {for (final p in Shift.i.places) '${p['name']}'}.toList();
    final names = pl.take(2).join(', ') + (pl.length > 2 ? tw(', тағы ${pl.length - 2}', ', ещё ${pl.length - 2}', ', ${pl.length - 2} more', ', yana ${pl.length - 2}', ', дагы ${pl.length - 2}') : '');
    final hi = n.hour >= 5 && n.hour < 12
        ? tw('Қайырлы таң', 'Доброе утро', 'Good morning', 'Xayrli tong', 'Кутман таң')
        : n.hour >= 12 && n.hour < 18
            ? tw('Қайырлы күн', 'Добрый день', 'Good afternoon', 'Xayrli kun', 'Кутман күн')
            : tw('Қайырлы кеш', 'Добрый вечер', 'Good evening', 'Xayrli kech', 'Кутман кеч');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0512),
        body: Listener(
          onPointerDown: (e) => _down = e.localPosition,
          onPointerMove: (e) => _bub.currentState?.push(e.localPosition, e.delta),
          onPointerUp: (e) {
            // Батырмалардың үстіндегі көпіршік жарылмайды
            final bottom = MediaQuery.sizeOf(context).height - 190;
            if (e.localPosition.dy < bottom && (e.localPosition - _down).distance < 12) _bub.currentState?.pop(e.localPosition);
          },
          child: Stack(fit: StackFit.expand, children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF7F97D6), Color(0xFFE9A27C), Color(0xFFFF8A2B), Color(0xFFE8461C), Color(0xFFA01F22), Color(0xFF4A0E27), Color(0xFF1B0820), Color(0xFF0D0512)],
                  stops: [0, .10, .20, .36, .50, .66, .80, 1],
                ),
              ),
            ),
            IgnorePointer(child: Bubbles(key: _bub, text: '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}', fast: step != null)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Column(children: [
                  Text([(widget.me['company'] as Map)['name'], roleName(d['role'])].where((x) => '$x'.isNotEmpty).join(' · ').toUpperCase(),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.6, color: Colors.white, shadows: _shade)),
                  const SizedBox(height: 10),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '$hi,\n', style: const TextStyle(fontFamily: 'BerikSerif', fontStyle: FontStyle.italic, fontWeight: FontWeight.w500)),
                      TextSpan(text: '${d['name']}'),
                    ]),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 34, height: 1.18, fontWeight: FontWeight.w600, color: Colors.white, shadows: _shade),
                  ),
                  const SizedBox(height: 10),
                  Text('${wdFull(n)}, ${dayMonth(n)}', style: const TextStyle(fontSize: 16, color: Colors.white, shadows: _shade)),
                  if (names.isNotEmpty) _line(Far.mapMarkerAlt, names),
                  if (start.isNotEmpty) _line(Far.clock, tw('Смена $start-де басталады', 'Смена с $start', 'Shift starts at $start', 'Smena $start da boshlanadi', 'Смена $start башталат')),
                ]),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (!Native.supported)
                  _hint(tw('Бетпен белгілеу әзірге тек iPhone-да бар', 'Отметка по лицу пока только на iPhone', 'Face check-in works only on iPhone for now', 'Yuz bilan belgilash hozircha faqat iPhone’da bor', 'Бет менен белгилөө азырынча iPhone’до гана бар'))
                else if (names.isEmpty)
                  _hint(tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место', 'The boss has not set the work place yet', 'Rahbar ish joyini hali belgilamagan', 'Жетекчи жумуш ордун али белгилей элек'))
                else if (face == 'none')
                  _hint(tw('Алдымен бетіңізді бір рет тіркеңіз', 'Сначала один раз зарегистрируйте лицо', 'Register your face once first', 'Avval yuzingizni bir marta ro‘yxatdan o‘tkazing', 'Адегенде бетиңизди бир жолу каттаңыз')),
                if (Native.supported && face == 'none')
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 64), shape: const StadiumBorder()),
                    onPressed: step == null ? enroll : null,
                    icon: step == null ? const Ico(Far.smile) : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
                    label: Text(step ?? tw('Бетімді тіркеу', 'Зарегистрировать лицо', 'Register my face', 'Yuzimni ro‘yxatga olish', 'Бетимди каттоо'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  )
                else
                  SwipeButton(text: tw('Жұмысты бастау', 'Начать работу', 'Start work', 'Ishni boshlash', 'Ишти баштоо'), icon: Far.signIn, step: step, onDone: Native.supported && names.isNotEmpty ? () => mark(true) : null),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white70, minimumSize: const Size(120, 44)),
                    onPressed: step == null ? Shift.i.skip : null,
                    child: Text(tw('Өткізіп жіберу', 'Пропустить', 'Skip', 'O‘tkazib yuborish', 'Өткөрүп жиберүү'), style: const TextStyle(fontSize: 14)),
                  ),
                ),
              ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _line(IconData i, String s) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Ico(i, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(child: Text(s, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Colors.white, shadows: _shade))),
        ]),
      );

  Widget _hint(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(s, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFD58A), fontWeight: FontWeight.w600)),
      );
}
