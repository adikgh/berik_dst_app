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
  static const _knob = 54.0;
  static const _round = TextStyle(fontFamily: 'StartRound', color: Colors.white, height: 1.22);
  static const _sans = TextStyle(fontFamily: 'StartSans', fontWeight: FontWeight.w500, color: Colors.white);

  Timer? _tick;
  final _bub = GlobalKey<BubblesState>();
  final _head = GlobalKey();
  late final _pull = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..repeat();
  bool _busy = false;
  Timer? _noteOff;
  (String, bool)? _note; // хабар, баптауға өту керек пе
  Offset _down = Offset.zero;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _noteOff?.cancel();
    _pull.dispose();
    _open.dispose();
    _wave.dispose();
    super.dispose();
  }

  /// Қате хабары жоғарыда шығады: астында батырма мен «Өткізіп жіберуді» жауып қалады екен
  @override
  void msg(String s, {bool settings = false, bool done = false}) {
    if (done) return super.msg(s, done: true);
    _noteOff?.cancel();
    _noteOff = Timer(const Duration(seconds: 8), () => setState(() => _note = null));
    setState(() => _note = (s, settings));
  }

  Rect? _words() {
    final b = _head.currentContext?.findRenderObject() as RenderBox?;
    return b == null || !b.hasSize ? null : b.localToGlobal(Offset.zero) & b.size;
  }

  /// Жоғарғы жазу: сәлемдесу, аты, күні мен жұмыс орны
  Widget _title(String hi, String name, String start, List<String> pl, DateTime n) {
    final cmp = '${(widget.me['company'] as Map)['name']}';
    // Бір әріппен аталған орын («F») түсініксіз, орнына компания аты тұрады
    final place = pl.isEmpty ? '' : pl.length > 1 ? tw('${pl.length} жұмыс орны', 'Рабочих мест: ${pl.length}', 'Work places: ${pl.length}', '${pl.length} ta ish joyi', '${pl.length} жумуш орду') : pl.first.length > 2 ? pl.first : cmp;
    final day = '${wdFull(n)}, ${dayMonth(n)}';
    final from = start.isEmpty ? '' : tw('Смена $start-де басталады', 'Смена с $start', 'Shift starts at $start', 'Smena $start da boshlanadi', 'Смена $start башталат');
    Widget chip(IconData i, String s) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Ico(i, size: 15, color: Colors.white),
            const SizedBox(width: 8),
            Flexible(child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: _sans.copyWith(fontSize: 15, shadows: _shade))),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(hi, textAlign: TextAlign.center, style: _round.copyWith(shadows: _shade, fontSize: 19)),
      const SizedBox(height: 4),
      Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: _round.copyWith(shadows: _shade, fontSize: 34, letterSpacing: -.6)),
      const SizedBox(height: 16),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [chip(Far.calendarAlt, day), if (place.isNotEmpty) chip(Far.mapMarkerAlt, place), if (from.isNotEmpty) chip(Far.clock, from)]),
    ]);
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
    setState(() {
      _busy = true;
      _note = null;
    });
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
    final hi = n.hour >= 5 && n.hour < 12
        ? tw('Қайырлы таң', 'Доброе утро', 'Good morning', 'Xayrli tong', 'Кутман таң')
        : n.hour >= 12 && n.hour < 18
            ? tw('Қайырлы күн', 'Добрый день', 'Good afternoon', 'Xayrli kun', 'Кутман күн')
            : tw('Қайырлы кеш', 'Добрый вечер', 'Good evening', 'Xayrli kech', 'Кутман кеч');
    final title = !Native.supported
        ? tw('Бетпен белгілеу әзірге тек iPhone-да бар', 'Отметка по лицу пока только на iPhone', 'Face check-in works only on iPhone for now', 'Yuz bilan belgilash hozircha faqat iPhone’da bor', 'Бет менен белгилөө азырынча iPhone’до гана бар')
        : pl.isEmpty
            ? tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место', 'The boss has not set the work place yet', 'Rahbar ish joyini hali belgilamagan', 'Жетекчи жумуш ордун али белгилей элек')
            : '${d['face']}' == 'none'
                ? tw('Бетті тіркеу', 'Регистрация лица', 'Register your face', 'Yuzni ro‘yxatga olish', 'Бетти каттоо')
                : tw('Жұмысты бастау', 'Начать работу', 'Start work', 'Ishni boshlash', 'Ишти баштоо');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0512),
        body: LayoutBuilder(builder: (context, box) {
          final h = box.maxHeight, w = box.maxWidth, low = MediaQuery.paddingOf(context).bottom, up = MediaQuery.paddingOf(context).top;
          // Батырма ортадан сәл төмен, бас бармақ еркін жетеді; сағат тұрған шар одан жоғары, жазудың астында
          final from = h * .66;
          final mid = max(h * .42, up + 262);
          final way = from - mid;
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
                const _Sky([Color(0xFF7F97D6), Color(0xFFE9A27C), Color(0xFFFF8A2B), Color(0xFFEE4B2B), Color(0xFFB02445), Color(0xFF64205A), Color(0xFF2C1650), Color(0xFF120C2C)], [0, .10, .21, .38, .53, .68, .83, 1]),
                // Бастапқы түс: шабдалыдан көкке дейін біртіндеп, қара мен қоңырсыз. Тартқан сайын ашылады
                FadeTransition(
                  opacity: ReverseAnimation(_pull),
                  child: const _Sky([Color(0xFFFFB783), Color(0xFFFF9468), Color(0xFFFA7168), Color(0xFFDD5680), Color(0xFFA9479B), Color(0xFF6A40AC), Color(0xFF3539AE), Color(0xFF1B2F9C)], [0, .16, .30, .43, .55, .67, .80, 1]),
                ),
                IgnorePointer(child: Bubbles(key: _bub, clear: _words, at: mid / h, pull: _pull, open: _open, text: '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}')),
                AnimatedBuilder(
                  animation: Listenable.merge([_pull, _open, _wave]),
                  builder: (_, __) {
                    final p = _pull.value.clamp(0.0, 1.0), o = _open.value;
                    final rest = (1 - p * 4).clamp(0.0, 1.0);
                    return Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: _Glow(h - from, (_ready ? 1 : .45) * (1 - Curves.easeIn.transform(p))))),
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
                      if (rest > 0) ...[
                        Positioned(
                          left: 24,
                          right: 24,
                          top: from + 50,
                          child: Opacity(
                            opacity: rest,
                            child: Semantics(
                              button: _ready,
                              onTap: _ready ? _go : null,
                              child: Column(children: [
                                Text(title, textAlign: TextAlign.center, style: _round.copyWith(fontSize: _ready ? 28 : 18, letterSpacing: -.4)),
                                if (_ready) ...[
                                  const SizedBox(height: 6),
                                  Text(tw('Батырманы жоғары тартыңыз', 'Потяните кнопку вверх', 'Swipe the button up', 'Tugmani yuqoriga torting', 'Баскычты өйдө тартыңыз'),
                                      textAlign: TextAlign.center, style: _sans.copyWith(fontSize: 16, color: const Color(0xE6FFFFFF))),
                                ],
                              ]),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 24,
                          right: 24,
                          bottom: low + 4,
                          child: Opacity(
                            opacity: rest,
                            child: Center(
                              child: TextButton(
                                style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(160, 50)),
                                onPressed: _busy ? null : Shift.i.skip,
                                child: Text(tw('Өткізіп жіберу', 'Пропустить', 'Skip', 'O‘tkazib yuborish', 'Өткөрүп жиберүү'), style: _sans.copyWith(fontSize: 16.5, color: const Color(0xE6FFFFFF))),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ]);
                  },
                ),
                // Ашылғандағы жазу
                IgnorePointer(
                  child: FadeTransition(
                    opacity: CurvedAnimation(parent: _open, curve: const Interval(.35, .8, curve: Curves.easeOut)),
                    child: SafeArea(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                          child: AnimatedOpacity(
                            key: _head,
                            duration: const Duration(milliseconds: 200),
                            opacity: _note == null ? 1 : 0,
                            child: _title(hi, '${d['name']}', start, pl, n),
                          ),
                        ),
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
                Positioned(
                  left: 16,
                  right: 16,
                  top: up + 12,
                  child: IgnorePointer(
                    ignoring: _note == null,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _note == null
                          ? const SizedBox(width: double.infinity)
                          : Semantics(
                              liveRegion: true,
                              child: Container(
                                key: ValueKey(_note),
                                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                                decoration: BoxDecoration(color: const Color(0xFFFFF7F2), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x33501008), blurRadius: 24, offset: Offset(0, 8))]),
                                child: Row(children: [
                                  const Ico(Far.infoCircle, size: 20, color: Color(0xFFD2452B)),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text(_note!.$1, style: _sans.copyWith(fontSize: 15.5, height: 1.35, color: const Color(0xFF2A1210)))),
                                  if (_note!.$2) TextButton(onPressed: Native.openSettings, child: Text(tw('Баптау', 'Настройки', 'Settings', 'Sozlamalar', 'Жөндөөлөр'))),
                                ]),
                              ),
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

/// Батырманың артындағы көк жарық: астынан көтеріліп, батырмадан сәл жоғары біртіндеп сөнеді
class _Glow extends CustomPainter {
  /// Батырма ортасының астынан биіктігі
  final double knob;
  final double a;
  const _Glow(this.knob, this.a);

  @override
  void paint(Canvas canvas, Size size) {
    if (a <= 0) return;
    final r = size.width * .86, h = knob + 150;
    canvas.save();
    canvas.translate(size.width / 2, size.height);
    canvas.scale(1, h / r);
    canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, r, [
            for (final (c, k) in const [(Color(0xFF2E6BFF), 1.0), (Color(0xFF1F5FFF), .95), (Color(0xFF1C57F5), .78), (Color(0xFF1F50E6), .5), (Color(0xFF2A4BD8), .22), (Color(0xFF3548CC), 0.0)]) c.withValues(alpha: k * a),
          ], const [0, .3, .5, .68, .84, 1]));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Glow o) => o.a != a || o.knob != knob;
}
