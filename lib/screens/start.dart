import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../native.dart';
import '../shift.dart';
import '../shift_actions.dart';
import '../t.dart';
import '../widgets/bubbles.dart';
import '../widgets/fa.dart';

/// Кірген соң бірінші шығатын бет: тек жұмысты бастау. Мәзір жоқ, басталған не өткізілген соң қалған беттер ашылады
class StartScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  const StartScreen({super.key, required this.me});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

/// Instagram-дағы видео бойынша (user 2026-12-23): көк жарықтағы ақ батырма төменнен жоғары тартылады, тартқан сайын бұлдыр көрініс ашылады,
/// соңына жеткенде үлкен шар ортаға жиналып, көпіршіктер айқындалады, сол кезде орын мен бет тексеріледі
class _StartScreenState extends State<StartScreen> with ShiftActions, TickerProviderStateMixin {
  static const _at = .5;
  static const _knob = 54.0;
  static const _sans = TextStyle(fontFamily: 'StartSans', fontWeight: FontWeight.w500, color: Colors.white);

  Timer? _tick;
  final _bub = GlobalKey<BubblesState>();
  late final _pull = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat();
  bool _busy = false;
  Offset _down = Offset.zero;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _pull.dispose();
    _open.dispose();
    _wave.dispose();
    super.dispose();
  }

  bool get _ready => Native.supported && Shift.i.places.isNotEmpty;

  void _drag(double dy, double way) {
    final was = _pull.value;
    _pull.value -= dy / way;
    if (was < .6 && _pull.value >= .6) HapticFeedback.selectionClick();
  }

  void _release(double speed) {
    if (_pull.value >= .6 || (_pull.value > .2 && speed < -900)) {
      _go();
    } else {
      _pull.animateTo(0, curve: Curves.easeOutBack);
    }
  }

  Future<void> _go() async {
    if (_busy || !_ready) return;
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    await _pull.animateTo(1, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    if (!mounted) return;
    _wave.stop();
    _open.forward();
    // Камера көрініс ашылып болған соң ғана шығады
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    await ('${Shift.i.d?['face']}' == 'none' ? enroll() : mark(true));
    // Басталса, бұл бет өзі жабылады. Бастау болмаса, батырма орнына қайтады
    if (!mounted || Shift.i.on) return;
    await _open.reverse();
    if (!mounted) return;
    await _pull.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeInOut);
    if (!mounted) return;
    _wave.repeat();
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = Shift.i.d!;
    final n = DateTime.now();
    final start = '${d['start']}';
    final pl = {for (final p in Shift.i.places) '${p['name']}'}.toList();
    final names = pl.take(pl.length > 2 ? 1 : 2).join(', ') + (pl.length > 2 ? tw(', тағы ${pl.length - 1}', ', ещё ${pl.length - 1}', ', ${pl.length - 1} more', ', yana ${pl.length - 1}', ', дагы ${pl.length - 1}') : '');
    final hi = n.hour >= 5 && n.hour < 12
        ? tw('Қайырлы таң', 'Доброе утро', 'Good morning', 'Xayrli tong', 'Кутман таң')
        : n.hour >= 12 && n.hour < 18
            ? tw('Қайырлы күн', 'Добрый день', 'Good afternoon', 'Xayrli kun', 'Кутман күн')
            : tw('Қайырлы кеш', 'Добрый вечер', 'Good evening', 'Xayrli kech', 'Кутман кеч');
    final label = !Native.supported
        ? tw('Бетпен белгілеу әзірге тек iPhone-да бар', 'Отметка по лицу пока только на iPhone', 'Face check-in works only on iPhone for now', 'Yuz bilan belgilash hozircha faqat iPhone’da bor', 'Бет менен белгилөө азырынча iPhone’до гана бар')
        : pl.isEmpty
            ? tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место', 'The boss has not set the work place yet', 'Rahbar ish joyini hali belgilamagan', 'Жетекчи жумуш ордун али белгилей элек')
            : '${d['face']}' == 'none'
                ? tw('Бетіңізді тіркеу үшін жоғары тартыңыз', 'Потяните вверх, чтобы зарегистрировать лицо', 'Swipe up to register your face', 'Yuzingizni ro‘yxatga olish uchun yuqoriga torting', 'Бетиңизди каттоо үчүн өйдө тартыңыз')
                : tw('Жұмысты бастау үшін жоғары тартыңыз', 'Потяните вверх, чтобы начать работу', 'Swipe up to start work', 'Ishni boshlash uchun yuqoriga torting', 'Ишти баштоо үчүн өйдө тартыңыз');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0512),
        body: LayoutBuilder(builder: (context, box) {
          final h = box.maxHeight, w = box.maxWidth, low = MediaQuery.paddingOf(context).bottom;
          final from = h - low - 122; // батырманың ортасы
          final way = from - h * _at;
          return Listener(
            onPointerDown: (e) => _down = e.localPosition,
            onPointerMove: (e) => _bub.currentState?.push(e.localPosition, e.delta),
            onPointerUp: (e) {
              if (_open.value > .9 && (e.localPosition - _down).distance < 12) _bub.currentState?.pop(e.localPosition);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: _busy || !_ready ? null : (_) => _pull.stop(),
              onVerticalDragUpdate: _busy || !_ready ? null : (e) => _drag(e.delta.dy, way),
              onVerticalDragEnd: _busy || !_ready ? null : (e) => _release(e.primaryVelocity ?? 0),
              onVerticalDragCancel: _busy || !_ready ? null : () => _release(0),
              child: Stack(fit: StackFit.expand, children: [
                const _Sky([Color(0xFF7F97D6), Color(0xFFE9A27C), Color(0xFFFF8A2B), Color(0xFFE8461C), Color(0xFFA01F22), Color(0xFF4A0E27), Color(0xFF1B0820), Color(0xFF0D0512)], [0, .10, .20, .36, .50, .66, .80, 1]),
                // Бастапқы күңгірт түс, тартқан сайын ашылады
                FadeTransition(
                  opacity: ReverseAnimation(_pull),
                  child: const _Sky([Color(0xFFFF9148), Color(0xFFFF6B40), Color(0xFFE05F48), Color(0xFF94503F), Color(0xFF54383A), Color(0xFF2C222B), Color(0xFF1C1822)], [0, .20, .34, .50, .64, .80, 1]),
                ),
                IgnorePointer(child: Bubbles(key: _bub, at: _at, pull: _pull, open: _open, text: '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}')),
                AnimatedBuilder(
                  animation: Listenable.merge([_pull, _open, _wave]),
                  builder: (_, __) {
                    final p = _pull.value.clamp(0.0, 1.0), o = _open.value;
                    final rest = (1 - p * 4).clamp(0.0, 1.0);
                    return Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: _Glow(low, (_ready ? 1 : .45) * (1 - Curves.easeIn.transform(p))))),
                      if (_ready && o < .3)
                        Positioned(
                          left: w / 2 - 60,
                          top: from - way * p - 60,
                          child: Opacity(
                            // Ортадағы сағатқа жеткенде мөлдірленіп, шарға айналады
                            opacity: (1 - .8 * ((p - .75) / .25).clamp(0.0, 1.0)) * (1 - o / .3),
                            child: SizedBox(
                              width: 120,
                              height: 120,
                              child: Stack(alignment: Alignment.center, children: [
                                if (rest > 0)
                                  Container(
                                    width: _knob + 62 * _wave.value,
                                    height: _knob + 62 * _wave.value,
                                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .55 * rest * (1 - _wave.value)), width: 1.2)),
                                  ),
                                Container(
                                  width: _knob,
                                  height: _knob,
                                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Color(0x59FFFFFF), blurRadius: 18)]),
                                  child: Center(child: Transform.translate(offset: Offset(0, -2 * sin(_wave.value * pi)), child: Opacity(opacity: rest, child: const Ico(Far.angleDoubleUp, size: 20, color: Color(0xFF4A5A78))))),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      if (rest > 0)
                        Positioned(
                          left: 24,
                          right: 24,
                          bottom: low + 4,
                          child: Opacity(
                            opacity: rest,
                            child: Column(children: [
                              Semantics(
                                button: _ready,
                                onTap: _ready ? _go : null,
                                child: Text(label, textAlign: TextAlign.center, style: _sans.copyWith(fontSize: 15)),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                style: TextButton.styleFrom(foregroundColor: const Color(0xB3FFFFFF), minimumSize: const Size(120, 44)),
                                onPressed: _busy ? null : Shift.i.skip,
                                child: Text(tw('Өткізіп жіберу', 'Пропустить', 'Skip', 'O‘tkazib yuborish', 'Өткөрүп жиберүү'), style: _sans.copyWith(fontSize: 13, color: const Color(0xB3FFFFFF))),
                              ),
                            ]),
                          ),
                        ),
                    ]);
                  },
                ),
                // Ашылғандағы жазу
                IgnorePointer(
                  child: FadeTransition(
                    opacity: CurvedAnimation(parent: _open, curve: const Interval(.35, .8, curve: Curves.easeOut)),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 28, 28, 0),
                        child: Column(children: [
                          Text('${(widget.me['company'] as Map)['name']}'.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: _sans.copyWith(fontSize: 11, letterSpacing: 2.4, shadows: _shade)),
                          const SizedBox(height: 12),
                          Text.rich(
                            TextSpan(children: [
                              TextSpan(text: '$hi,\n', style: const TextStyle(fontFamily: 'StartSerif', fontStyle: FontStyle.italic, fontWeight: FontWeight.w400, letterSpacing: -.2)),
                              TextSpan(text: '${d['name']}'),
                            ]),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: _sans.copyWith(fontSize: 33, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.6, shadows: _shade),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            ['${wdFull(n)}, ${dayMonth(n)}', if (start.isNotEmpty) tw('Смена $start-де басталады', 'Смена с $start', 'Shift starts at $start', 'Smena $start da boshlanadi', 'Смена $start башталат'), if (names.isNotEmpty) names].join('\n'),
                            textAlign: TextAlign.center,
                            style: _sans.copyWith(fontSize: 14, height: 1.45, color: const Color(0xE6FFFFFF), shadows: _shade),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                // Қазір не тексеріліп жатыр
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: low + 40,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: step == null ? 0 : 1,
                      duration: const Duration(milliseconds: 250),
                      child: Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(color: const Color(0xFFFFF4F1), borderRadius: BorderRadius.circular(28)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF4A0E27))),
                          const SizedBox(width: 12),
                          Flexible(child: Text(step ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: _sans.copyWith(fontSize: 16, color: const Color(0xFF2A0A18)))),
                        ]),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }

  /// Көпіршік мәтіннің артынан өткенде жазу оқылып тұрсын
  static const _shade = [Shadow(color: Color(0x59501008), blurRadius: 10)];
}

class _Sky extends StatelessWidget {
  final List<Color> colors;
  final List<double> stops;
  const _Sky(this.colors, this.stops);
  @override
  Widget build(BuildContext context) =>
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops)));
}

/// Батырманың артындағы көк жарық: төменнен шығып тұрған күмбез
class _Glow extends CustomPainter {
  final double low, a;
  const _Glow(this.low, this.a);

  @override
  void paint(Canvas canvas, Size size) {
    if (a <= 0) return;
    final r = size.width * .66, h = low + 196;
    canvas.save();
    canvas.translate(size.width / 2, size.height);
    canvas.scale(1, h / r);
    canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, r, [
            for (final (c, k) in const [(Color(0xFF4C86FF), 1.0), (Color(0xFF0A5BFF), 1.0), (Color(0xFF0648E0), .95), (Color(0xFF0434A8), .7), (Color(0xFF042A80), 0.0)]) c.withValues(alpha: k * a),
          ], const [0, .42, .68, .84, 1]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Glow o) => o.a != a || o.low != low;
}
