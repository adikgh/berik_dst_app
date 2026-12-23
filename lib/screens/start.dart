import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../music.dart';
import '../native.dart';
import '../shift.dart';
import '../shift_actions.dart';
import '../t.dart';
import '../widgets/bubbles.dart';
import '../widgets/fa.dart';
import '../widgets/sea.dart';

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
  static const _knob = 62.0;
  static const _round = TextStyle(fontFamily: 'StartRound', color: Colors.white, height: 1.22);
  static const _small = TextStyle(fontFamily: 'StartRound', color: Colors.white, fontSize: 16, height: 1.25);

  Timer? _tick;
  final _bub = GlobalKey<BubblesState>();
  final _head = GlobalKey();
  late final _pull = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final _wave = AnimationController(vsync: this, duration: Duration(milliseconds: (_Beat.loop * 1000).round()))..repeat();
  bool _busy = false;
  Timer? _noteOff;
  (String, bool, bool)? _note; // хабар, баптауға өту керек пе, жақсы хабар ма
  Offset _down = Offset.zero;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
    Music.i.start(() => _at);
  }

  /// Тыныс айналымының қазіргі секунды
  double get _at => _wave.value * _Beat.loop;

  @override
  void dispose() {
    Music.i.stop();
    _tick?.cancel();
    _noteOff?.cancel();
    _pull.dispose();
    _open.dispose();
    _wave.dispose();
    super.dispose();
  }

  /// Қате хабары жоғарыда шығады: астында батырма мен «Өткізіп жіберуді» жауып қалады екен
  @override
  void msg(String s, {bool settings = false, bool done = false, bool good = false}) {
    if (done) return super.msg(s, done: true);
    _noteOff?.cancel();
    _noteOff = Timer(const Duration(seconds: 8), () => setState(() => _note = null));
    setState(() => _note = (s, settings, good));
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
    final from = start.isEmpty ? '' : tw('смена $start', 'смена $start', 'shift $start', 'smena $start', 'смена $start');
    final where = [if (place.isNotEmpty) place, if (from.isNotEmpty) from].join(', ');
    Widget chip(IconData i, String s) => Container(
          padding: const EdgeInsets.fromLTRB(13, 7, 15, 7),
          // Шыны: ені мәтініне сай, жұқа ашық жиегі бар (user 2026-12-23)
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x40FFFFFF), Color(0x1FFFFFFF)]),
            border: Border.all(color: const Color(0x80FFFFFF)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Ico(i, size: 15, color: Colors.white),
            const SizedBox(width: 8),
            Flexible(child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: _small.copyWith(shadows: _shade))),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(hi, textAlign: TextAlign.center, style: _round.copyWith(shadows: _shade, fontSize: 20)),
      const SizedBox(height: 4),
      Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: _round.copyWith(shadows: _shade, fontSize: 34, letterSpacing: -.6)),
      const SizedBox(height: 16),
      chip(Far.calendarAlt, day),
      if (where.isNotEmpty) ...[const SizedBox(height: 8), chip(place.isEmpty ? Far.clock : Far.mapMarkerAlt, where)],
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
      _pull.animateTo(0, duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
    }
  }

  Future<void> _go() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    HapticFeedback.mediumImpact();
    await _pull.animateTo(1, duration: const Duration(milliseconds: 600), curve: Curves.easeOutCubic);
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
    await _pull.animateTo(0, duration: const Duration(milliseconds: 700), curve: Curves.easeInOutCubic);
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
        ? tw('Бетпен белгілеу тек телефондағы программада бар', 'Отметка по лицу есть только в приложении на телефоне', 'Face check-in works only in the phone app', 'Yuz bilan belgilash faqat telefondagi ilovada bor', 'Бет менен белгилөө телефондогу программада гана бар')
        : pl.isEmpty
            ? tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место', 'The boss has not set the work place yet', 'Rahbar ish joyini hali belgilamagan', 'Жетекчи жумуш ордун али белгилей элек')
            : '${d['face']}' == 'none'
                ? tw('Бетті тіркеу', 'Регистрация лица', 'Register your face', 'Yuzni ro‘yxatga olish', 'Бетти каттоо')
                : tw('Жұмысты бастау', 'Начать работу', 'Start work', 'Ishni boshlash', 'Ишти баштоо');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF1C3F4B),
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
                // Теңізде күн шығады; ашылғанда да сол көрініс қалады (user 2026-12-23)
                Sea(pull: _pull, top: mid / h, breath: () => _Beat.push(_at) * (1 - _pull.value.clamp(0.0, 1.0))),
                IgnorePointer(child: Bubbles(key: _bub, clear: _words, at: mid / h, pull: _pull, open: _open, text: '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}')),
                AnimatedBuilder(
                  animation: Listenable.merge([_pull, _open, _wave]),
                  builder: (_, __) {
                    final p = _pull.value.clamp(0.0, 1.0), o = _open.value;
                    final rest = (1 - p * 4).clamp(0.0, 1.0);
                    return Stack(children: [
                      if (_ready && o < .3)
                        Positioned(
                          left: w / 2 - 80,
                          top: from - way * p - 80,
                          child: Opacity(
                            // Ортадағы сағатқа жеткенде мөлдірленіп, шарға айналады
                            opacity: (1 - .8 * ((p - .75) / .25).clamp(0.0, 1.0)) * (1 - o / .3),
                            child: CustomPaint(size: const Size(160, 160), painter: _Beat(_knob, _at, 1 - p, rest)),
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
                                Text(title, textAlign: TextAlign.center, style: _round.copyWith(shadows: _shade, fontSize: _ready ? 28 : 18, letterSpacing: -.4)),
                                if (_ready) ...[
                                  const SizedBox(height: 6),
                                  Text(tw('Батырманы жоғары тартыңыз', 'Потяните кнопку вверх', 'Swipe the button up', 'Tugmani yuqoriga torting', 'Баскычты өйдө тартыңыз'),
                                      textAlign: TextAlign.center, style: _small.copyWith(shadows: _shade)),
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
                                child: Text(tw('Өткізіп жіберу', 'Пропустить', 'Skip', 'O‘tkazib yuborish', 'Өткөрүп жиберүү'), style: _small.copyWith(shadows: _shade)),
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
                if (Native.supported)
                  Positioned(
                    right: 12,
                    top: up + 8,
                    child: FadeTransition(
                      opacity: ReverseAnimation(CurvedAnimation(parent: _pull, curve: const Interval(0, .5))),
                      child: _MusicButton(onTap: _busy ? null : () => Music.i.toggle(_at)),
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
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFFE2701A))),
                          const SizedBox(width: 12),
                          Flexible(child: Text(step ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: _small.copyWith(color: const Color(0xFF2A2438)))),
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
                                decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x331A2238), blurRadius: 24, offset: Offset(0, 8))]),
                                child: Row(children: [
                                  _note!.$3 ? const Ico(Far.checkCircle, size: 20, color: Color(0xFF0EA768)) : const Ico(Far.infoCircle, size: 20, color: Color(0xFFD2452B)),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text(_note!.$1, style: _small.copyWith(height: 1.35, color: const Color(0xFF2A2438)))),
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
  static const _shade = [Shadow(color: Color(0x8C1A2238), blurRadius: 12), Shadow(color: Color(0x591A2238), blurRadius: 3)];
}

/// Әуенді өшіріп қосу: белгісі ойнату мен тоқтатудың арасында жайлап ауысады
class _MusicButton extends StatefulWidget {
  final VoidCallback? onTap;
  const _MusicButton({required this.onTap});

  @override
  State<_MusicButton> createState() => _MusicButtonState();
}

class _MusicButtonState extends State<_MusicButton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450), value: Music.i.on.value ? 1 : 0);

  void _sync() => _c.animateTo(Music.i.on.value ? 1 : 0, curve: Curves.easeInOutCubic);

  @override
  void initState() {
    super.initState();
    Music.i.on.addListener(_sync);
  }

  @override
  void dispose() {
    Music.i.on.removeListener(_sync);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tw('Әуен', 'Музыка', 'Music', 'Musiqa', 'Обон'),
        onPressed: widget.onTap,
        style: IconButton.styleFrom(backgroundColor: const Color(0x422B2546), disabledBackgroundColor: const Color(0x422B2546), fixedSize: const Size(46, 46)),
        icon: AnimatedIcon(icon: AnimatedIcons.play_pause, progress: _c, color: Colors.white, size: 24),
      );
}

/// Бастау батырмасы: судағы кішкентай күн (user 2026-12-23: баяу, бірақ тірі). Тыныс алғандай кеңейіп жиналады,
/// айналасына жарық толқын тарайды, іші жылтырап, жебелер жоғары ағады. Бәрі баяу
class _Beat extends CustomPainter {
  static const loop = 22.0;

  /// Тыныстың басталатын уақыты (секунд) мен күші: 22 секундта төрт рет, әуен де осымен бірге тыныстайды
  static const _beats = [(0.0, .8), (5.2, 1.0), (11.2, .75), (16.6, .95)];
  static const _warm = Color(0xFFFFD68C);

  final double knob;
  final double t;

  /// 1 тұрғанда, тартып болғанда 0
  final double calm;

  /// Жазулар сияқты: тарта бастағанда-ақ сөнеді
  final double rest;
  const _Beat(this.knob, this.t, this.calm, this.rest);

  /// Бір тыныс: 2,6 секунд көтеріліп, 3,4 секунд басылады
  static double _hit(double x) => x <= 0 || x >= 6 ? 0 : x < 2.6 ? (1 - cos(x / 2.6 * pi)) / 2 : (1 + cos((x - 2.6) / 3.4 * pi)) / 2;

  /// [t] секундтағы тыныс, 0..1
  static double push(double t) {
    var v = 0.0;
    for (final (at, k) in _beats) {
      v = max(v, k * _hit((t - at) % loop));
    }
    return v;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final b = push(t);
    final r = knob / 2 * (1 + .24 * b * calm);
    final far = min(r * (1.9 + 1.5 * b), size.width);
    Color warm(double a) => _warm.withValues(alpha: (a * calm).clamp(0, 1));
    canvas.drawCircle(c, far, Paint()..shader = ui.Gradient.radial(c, far, [warm(.38 + .42 * b), warm(.38 + .42 * b), warm(.12 + .20 * b), warm(0)], [0, r * .8 / far, .62, 1]));
    // Бірінен соң бірі тарайтын үш шеңбер; айналым соңында үзілмей жалғасады (22 = 3 × 7,33)
    for (var i = 0; i < 3; i++) {
      final p = (t / (loop / 3) + i / 3) % 1;
      canvas.drawCircle(
          c,
          r * (1.02 + 1.7 * p),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * (.09 - .05 * p)
            ..color = warm(.5 * sin(p * pi) * (1 - p)));
    }
    canvas.drawCircle(c, r, Paint()..shader = ui.Gradient.radial(c - Offset(r * .3, r * .4), r * 1.3, const [Colors.white, Color(0xFFFFE9BD)]));
    // Ішіндегі жарық баяу айналып жүреді
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    for (final (turn, from, col) in const [(1, 0.0, Color(0xFFFFBE60)), (-1, 2.4, Color(0xFFFFE296))]) {
      final a = t / loop * 2 * pi * turn + from;
      final o = c + Offset(cos(a), sin(a)) * r * .55;
      canvas.drawCircle(o, r * .95, Paint()..shader = ui.Gradient.radial(o, r * .95, [col.withValues(alpha: .55), col.withValues(alpha: 0)]));
    }
    canvas.restore();
    if (rest <= 0) return;
    // Жұмыр ұшты жебелер бірінен соң бірі жоғары ағады
    final s = r / 31;
    for (var i = 0; i < 3; i++) {
      final p = (t / (loop / 5) + i / 3) % 1;
      final y = c.dy + (17 - 34 * p) * s;
      canvas.drawPath(
          Path()
            ..moveTo(c.dx - 9 * s, y + 4 * s)
            ..lineTo(c.dx - 1.8 * s, y - 2.8 * s)
            ..quadraticBezierTo(c.dx, y - 4.4 * s, c.dx + 1.8 * s, y - 2.8 * s)
            ..lineTo(c.dx + 9 * s, y + 4 * s),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.6 * s
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFFE2701A).withValues(alpha: rest * pow(sin(p * pi), 1.3)));
    }
  }

  @override
  bool shouldRepaint(_Beat o) => o.t != t || o.rest != rest || o.calm != calm || o.knob != knob;
}
