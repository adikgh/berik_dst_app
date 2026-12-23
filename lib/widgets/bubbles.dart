import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Сабын көпіршіктері: ортадағы шардан ұшып шығып, экранға қарай үлкейе береді. Саусақпен итеріледі, басса жарылады.
/// Суреттер аватарларға таңдалған иконкалардың қозғалмайтын түрі (тағам, жануар, елес): assets/img/bubbles.webp, 6×6, шығу тегі LICENSE.txt ішінде.
/// Бет ауыр болмасын: әр көпіршік бір рет салынып суретке айналады, кадр сайын тек сол суреттер орналастырылады.
class Bubbles extends StatefulWidget {
  /// Ортадағы шардың ішіндегі жазу (сағат)
  final String text;

  /// Шардың биіктігі, экран үлесімен
  final double at;

  /// 0..1: саусақ қаншалықты тартты. Соған қарай бұлдыр көпіршіктер көріне бастайды
  final Animation<double> pull;

  /// 0..1: ашылу. Үлкен шар бүкіл экраннан ортаға жиналады, соның артынан бәрі айқындалады
  final Animation<double> open;
  /// Жоғарғы жазудың орны: ашылғанда көпіршіктер оның үстіне шықпайды
  final Rect? Function()? clear;
  const Bubbles({super.key, required this.text, required this.pull, required this.open, this.at = .5, this.clear});

  @override
  State<Bubbles> createState() => BubblesState();
}

class BubblesState extends State<Bubbles> with SingleTickerProviderStateMixin {
  static const _count = 28;
  static const ballR = 50.0;

  static ui.Image? _sharp, _soft;
  final _rnd = Random();
  final _frame = ValueNotifier(0);
  final List<_Bubble> _all = [];
  final List<_Drop> _drops = [];
  late final Ticker _ticker = createTicker(_step);
  Duration _last = Duration.zero;
  double _time = 0;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < _count; i++) {
      _all.add(_Bubble()..reset(_rnd, i)..p = _rnd.nextDouble());
    }
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Телефонда қозғалыс өшірулі болса, көпіршіктер орнында тұрады
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  Offset get _mid => Offset(_size.width / 2, _size.height * widget.at);

  void _step(Duration now) {
    final dt = min((now - _last).inMicroseconds / 1e6, .05);
    _last = now;
    if (_sharp == null || _size.isEmpty) return;
    _time += dt;
    final drag = exp(-2.0 * dt);
    for (final b in _all) {
      b.p += dt / b.life;
      b.off += b.vel * dt;
      b.vel *= drag;
      if (b.p >= 1) b.reset(_rnd, _rnd.nextInt(1000));
    }
    for (final d in _drops) {
      d.age += dt;
      d.at += d.vel * dt;
      d.vel *= drag;
    }
    _drops.removeWhere((d) => d.age > d.life);
    if (widget.pull.value > 0) _frame.value++;
  }

  /// Саусақ жүрген жерден көпіршіктер қашады, артында ұсақтары қалады
  void push(Offset at, Offset delta) {
    if (widget.open.value < .7) return;
    for (final b in _all) {
      final v = b.pos(_mid, _size) - at;
      final d = max(v.distance, 1.0), reach = 70 + b.radius;
      if (d < reach) b.vel += v / d * (1 - d / reach) * 240 + delta * 5 * (1 - d / reach);
    }
    if (delta.distance > 1.5 && _drops.length < 60) _spray(at, 1, 30);
  }

  /// Басылған көпіршік жарылады
  bool pop(Offset at) {
    _Bubble? hit;
    for (final b in _all) {
      if (b.p > .05 && (b.pos(_mid, _size) - at).distance < b.radius + 6 && (hit == null || b.p > hit.p)) hit = b;
    }
    if (hit == null) return false;
    HapticFeedback.lightImpact();
    _spray(hit.pos(_mid, _size), 14, 60 + hit.radius * 2.4);
    hit.reset(_rnd, _rnd.nextInt(1000));
    return true;
  }

  void _spray(Offset at, int n, double v) {
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * 2 * pi;
      _drops.add(_Drop(at + Offset(cos(a), sin(a)) * _rnd.nextDouble() * 12, Offset(cos(a), sin(a)) * v * (.4 + _rnd.nextDouble()), 1.5 + _rnd.nextDouble() * 4, .5 + _rnd.nextDouble() * .7));
    }
  }

  Future<void> _load() async {
    if (_sharp == null) {
      final data = await rootBundle.load('assets/img/bubbles.webp');
      final src = (await (await ui.instantiateImageCodec(data.buffer.asUint8List())).getNextFrame()).image;
      final sharp = await _atlas(src, _cell, 0);
      _soft ??= await _atlas(src, _cell / 2, 5);
      _sharp = sharp;
      src.dispose();
    }
    if (mounted) _frame.value++;
  }

  static const _cell = 256.0;
  static const _pics = 36, _cols = 8, _rows = 5;

  /// 36 суретті көпіршік пен 4 бос көпіршік бір суретте, 8×5
  static Future<ui.Image> _atlas(ui.Image src, double cell, double blur) async {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var i = 0; i < _cols * _rows; i++) {
      c.save();
      c.translate(i % _cols * cell, (i ~/ _cols) * cell);
      c.clipRect(Rect.fromLTWH(0, 0, cell, cell));
      if (blur > 0) c.saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal));
      _bubble(c, src, i, cell);
      if (blur > 0) c.restore();
      c.restore();
    }
    final pic = rec.endRecording();
    final out = await pic.toImage((cell * _cols).round(), (cell * _rows).round());
    pic.dispose();
    return out;
  }

  static const _tones = [
    [Color(0xFFFFE9C9), Color(0xFFFFB45E)],
    [Color(0xFFE3F1FF), Color(0xFF8DB8F2)],
    [Color(0xFFFFE3EC), Color(0xFFF58FB0)],
    [Color(0xFFFFF6C9), Color(0xFFFFCF4A)],
    [Color(0xFFDDF8EA), Color(0xFF6FCFA0)],
  ];

  static void _bubble(Canvas c, ui.Image src, int i, double cell) {
    final o = Offset(cell / 2, cell / 2), r = cell * .40;
    final box = Rect.fromCircle(center: o, radius: r);
    if (i < _pics) {
      final t = _tones[i % _tones.length];
      c.save();
      c.clipPath(Path()..addOval(box));
      c.drawRect(box, Paint()..shader = ui.Gradient.radial(o + Offset(-r * .3, -r * .5), r * 1.9, t));
      final k = r * 1.42;
      c.drawImageRect(src, Rect.fromLTWH(i % 6 * 256, i ~/ 6 * 256, 256, 256), Rect.fromCenter(center: o, width: k, height: k), Paint()..filterQuality = FilterQuality.high);
      c.restore();
    } else {
      c.drawCircle(o, r, Paint()..shader = ui.Gradient.radial(o, r, const [Color(0x0FFFFFFF), Color(0x1FFFFFFF), Color(0x73E4FFF3)], const [0, .68, 1]));
      // Астыңғы жақтағы жарық шағылысы: бос шар да таза шыныдай көрінсін
      c.drawArc(Rect.fromCircle(center: o, radius: r * .78), .35, 1.1, false, Paint()..style = PaintingStyle.stroke..strokeWidth = r * .09..strokeCap = StrokeCap.round..color = const Color(0x73FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * .012));
    }
    // Шеттегі кемпірқосақ жылтыры
    rim(c, o, r, cell * .034, i * .7, i < _pics ? 1 : .9);
    // Жарық түскен жері
    c.drawOval(Rect.fromCenter(center: o + Offset(-r * .42, -r * .52), width: r * .5, height: r * .34),
        Paint()..shader = ui.Gradient.radial(o + Offset(-r * .42, -r * .52), r * .25, const [Color(0xD9FFFFFF), Color(0x00FFFFFF)]));
    c.drawCircle(o + Offset(r * .5, r * .56), r * .07, Paint()..color = const Color(0x99FFFFFF)..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * .008));
  }

  static void rim(Canvas c, Offset o, double r, double w, double turn, double a) {
    const l = [Color(0xFFFFFFFF), Color(0xFFB7F5E4), Color(0xFFFFF3A8), Color(0xFFFFB7D9), Color(0xFFC9B8FF), Color(0xFFA9DBFF), Color(0xFFFFFFFF)];
    final box = Rect.fromCircle(center: o, radius: r);
    final sh = SweepGradient(colors: [for (final x in l) x.withValues(alpha: a)], transform: GradientRotation(turn)).createShader(box);
    c.drawCircle(o, r - w, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 2.6..shader = sh..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 1.1));
    c.drawCircle(o, r - w * .4, Paint()..style = PaintingStyle.stroke..strokeWidth = w * .7..shader = sh);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        _size = box.biggest;
        return RepaintBoundary(child: CustomPaint(size: _size, painter: _Paint(this, widget.text)));
      });
}

class _Bubble {
  double p = 0, life = 10, ang = 0, reach = 1, big = 40;
  int cell = 0;
  Offset off = Offset.zero, vel = Offset.zero;

  void reset(Random r, int i) {
    p = 0;
    life = 9 + r.nextDouble() * 8;
    ang = r.nextDouble() * 2 * pi;
    reach = .75 + r.nextDouble() * .5;
    // Көбі ұсақ, анда-санда біреуі жақындап келеді
    big = r.nextDouble() < .22 ? 62 + r.nextDouble() * 26 : 20 + r.nextDouble() * 26;
    cell = r.nextDouble() < .16 ? BubblesState._pics + r.nextInt(4) : i % BubblesState._pics;
    off = vel = Offset.zero;
  }

  double get radius => 7 + big * pow(p, 1.25);

  Offset pos(Offset mid, Size s) {
    final far = s.longestSide * .5 * reach;
    final d = BubblesState.ballR * .7 + far * pow(p, 1.15);
    final a = ang + sin(p * 5 + ang * 3) * .12;
    return mid + Offset(cos(a) * d * .82, sin(a) * d) + off;
  }
}

class _Drop {
  Offset at, vel;
  final double r, life;
  double age = 0;
  _Drop(this.at, this.vel, this.r, this.life);
}

class _Paint extends CustomPainter {
  final BubblesState s;
  final String text;
  _Paint(this.s, this.text) : super(repaint: Listenable.merge([s._frame, s.widget.pull, s.widget.open]));

  @override
  void paint(Canvas canvas, Size size) {
    final sharp = BubblesState._sharp, soft = BubblesState._soft;
    final fade = Curves.easeOut.transform(s.widget.pull.value.clamp(0, 1));
    if (sharp == null || soft == null || fade == 0) return;
    canvas.clipRect(Offset.zero & size);
    final mid = s._mid;
    final k = Curves.easeInOutCubic.transform(s.widget.open.value);
    final ring = size.longestSide * .74 * (1 - k) + BubblesState.ballR * k;
    // Тартып жатқанда бұлдырлығы азая береді
    final haze = 1 - .35 * s.widget.pull.value.clamp(0.0, 1.0);

    void draw(ui.Image img, int cell, Offset o, double r, double a) {
      if (a <= .01) return;
      final w = img.width / BubblesState._cols, h = r / .40 / 2;
      canvas.drawImageRect(img, Rect.fromLTWH(cell % BubblesState._cols * w, (cell ~/ BubblesState._cols) * w, w, w), Rect.fromCenter(center: o, width: h * 2, height: h * 2),
          Paint()..color = Color.fromRGBO(255, 255, 255, a)..filterQuality = FilterQuality.medium);
    }

    // Жазу шыққан сайын оның тұсындағы көпіршіктер сөнеді
    final words = k > 0 ? s.widget.clear?.call() : null;
    final hide = ((s.widget.open.value - .3) / .35).clamp(0.0, 1.0);
    double near(Offset o, double r) {
      if (words == null) return 1;
      final d = (o - Offset(o.dx.clamp(words.left, words.right), o.dy.clamp(words.top, words.bottom))).distance - r;
      return 1 - hide * (1 - (d / 26).clamp(0.0, 1.0));
    }

    for (final b in List.of(s._all)..sort((a, c) => a.radius.compareTo(c.radius))) {
      final o = b.pos(mid, size);
      // Жазуға жақындағаны күңгірттеніп тұрмай, кішірейіп жоғалады
      final n = near(o, b.radius), r = b.radius * (.35 + .65 * n);
      // Сағаттың үстінде көпіршік болмайды: шардың шетінен шығады
      final out = 1 - k * (1 - (((o - mid).distance - ring + r) / (2 * r)).clamp(0.0, 1.0));
      final a = fade * (b.p / .07).clamp(0.0, 1.0) * ((1 - b.p) / .12).clamp(0.0, 1.0) * (n * 3).clamp(0.0, 1.0) * out;
      // Шардың ішінде қалғаны әлі бұлдыр, тым жақындағаны да бұлдырайды
      var blur = b.big > 60 ? ((b.p - .72) / .16).clamp(0.0, 1.0) : 0.0;
      if (k < 1) blur = max(blur, ((ring - (o - mid).distance) / 40).clamp(0.0, 1.0));
      if (blur < 1) draw(sharp, b.cell, o, r, a * (blur > 0 ? 1 - blur * blur : 1));
      if (blur > 0) draw(soft, b.cell, o, r * (1 + blur * .55 * haze), a * (.35 + .65 * blur) * (blur < .02 ? 0 : 1) * (1 - .2 * blur));
    }
    final dot = Paint()..style = PaintingStyle.stroke..strokeWidth = 1;
    for (final d in s._drops) {
      dot.color = Colors.white.withValues(alpha: .75 * (1 - d.age / d.life));
      canvas.drawCircle(d.at, d.r, dot);
    }

    // Ортадағы шар
    if (k > 0) {
    canvas.drawCircle(mid, ring, Paint()..shader = ui.Gradient.radial(mid, ring, [Color.fromRGBO(255, 255, 255, .10 * k), Color.fromRGBO(255, 255, 255, .15 * k), Color.fromRGBO(214, 255, 236, .10 + .34 * k)], const [0, .7, 1]));
    BubblesState.rim(canvas, mid, ring, 5 - 3 * k, s._time * .5, (1 - k * .35) * (k * 6).clamp(0.0, 1.0));
    }
    {
      final t = TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontFamily: 'StartRound', fontSize: 25, letterSpacing: -.4, color: Colors.white.withValues(alpha: fade), fontFeatures: const [ui.FontFeature.tabularFigures()])),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, mid - Offset(t.width / 2, t.height / 2));
      t.dispose();
    }
  }

  @override
  bool shouldRepaint(_Paint old) => old.text != text;
}
