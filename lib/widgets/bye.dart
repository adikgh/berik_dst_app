import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// «Кеттім» батырмасының көрінісі: әр лауазымда өзінікі (user 2026-12-23)
enum Bye {
  /// Күн батып, ай шығады
  sun,

  /// Скутер үйге жетеді
  road,

  /// Ұшақ артына із қалдырады
  plane,

  /// Сұйық жарық толады
  liquid;

  /// Кірген адамдікі, бөлімдері белгілі болғанда home.dart қояды
  static Bye mine = sun;

  /// Курьер: үйге жол. Админ мен Раздача: ұшақ. Менеджер мен Опер: сұйық жарық. Повар мен қалғандары: күн батады
  static Bye of(List<String> secs) {
    if (secs.contains('courier')) return road;
    if (secs.contains('team')) return plane;
    if (secs.contains('orders')) return liquid;
    if (secs.contains('dist')) return plane;
    return sun;
  }
}

/// Көріністегі суреттер (Fluent Emoji, MIT); бір рет ашылып, жадта қалады
class ByeArt {
  static final Map<String, ui.Image> _all = {};
  static Future<void>? _load;

  static Future<void> load() => _load ??= Future.wait([
        for (final n in const ['scooter', 'house', 'plane', 'cloud'])
          () async {
            final data = await rootBundle.load('assets/img/$n.webp');
            final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
            _all[n] = (await codec.getNextFrame()).image;
          }(),
      ]).then<void>((_) {}, onError: (_) => _load = null);

  static ui.Image? of(String n) => _all[n];
}

/// Батырманың фоны мен тұтқасы. [k] сырғыту 0..1, [t] секунд, [v] сырғыту жылдамдығы 0..1
class ByePainter extends CustomPainter {
  final Bye kind;
  final double Function() k;
  final double Function() t;
  final double Function() v;
  ByePainter({required this.kind, required this.k, required this.t, required this.v, required Listenable repaint}) : super(repaint: repaint);

  static Color _mix(int a, int b, double k) => Color.lerp(Color(a), Color(b), k)!;
  static Color _mix3(int a, int b, int c, double k) => k < .5 ? _mix(a, b, k * 2) : _mix(b, c, k * 2 - 1);
  static double _in(double x) => x.clamp(0.0, 1.0);
  static double _ease(double x) => x * x * (3 - 2 * x);
  static Paint _white(double a) => Paint()..color = Colors.white.withValues(alpha: _in(a));

  static void _pic(Canvas c, String name, Offset at, double size, {double turn = 0, bool flip = false, double alpha = 1}) {
    final i = ByeArt.of(name);
    if (i == null || alpha <= 0) return;
    final q = size / max(i.width, i.height);
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    if (flip) c.scale(-1, 1);
    c.drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), Rect.fromCenter(center: Offset.zero, width: i.width * q, height: i.height * q),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: _in(alpha)));
    c.restore();
  }

  /// Төбе сызығы: әр 6 нүкте сайын [y] биіктігі
  static void _hill(Canvas c, Size s, Color color, double Function(double x) y) {
    final p = Path()..moveTo(0, s.height);
    for (var x = 0.0; x <= s.width + 6; x += 6) {
      p.lineTo(x, y(x));
    }
    p
      ..lineTo(s.width + 6, s.height)
      ..close();
    c.drawPath(p, Paint()..color = color);
  }

  static void _glow(Canvas c, Offset at, double r, Color color) =>
      c.drawCircle(at, r, Paint()..shader = ui.Gradient.radial(at, r, [color, color.withValues(alpha: 0)]));

  static void _back(Canvas c, Size s, Color a, Color b, {bool down = true}) =>
      c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, down ? Offset(0, s.height) : Offset(s.width, 0), [a, b]));

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(h / 2)));
    final k = _in(this.k());
    final x = h / 2 + (size.width - h) * k;
    switch (kind) {
      case Bye.sun:
        _sun(canvas, size, k, x, t());
      case Bye.road:
        _road(canvas, size, k, t(), _in(v()));
      case Bye.plane:
        _plane(canvas, size, k, x, t());
      case Bye.liquid:
        _liquid(canvas, size, k, x, t(), _in(v()));
    }
    canvas.restore();
  }

  void _sun(Canvas c, Size s, double k, double x, double t) {
    final w = s.width, h = s.height, e = _ease(k), day = 1 - _in((e - .55) / .35);
    _back(c, s, _mix3(0xFF2F8FE0, 0xFF6A4FA8, 0xFF0B1440, e), _mix3(0xFFA9DEFA, 0xFFFF9A5C, 0xFF2C3A7C, e));
    if (e > .5) {
      for (var i = 0; i < 26; i++) {
        c.drawCircle(Offset((i * 61.7) % w, (i * 23.3) % (h * .7) + 4), .6 + (i % 3) * .45, _white(_in((e - .5) * 2.4) * (.45 + .55 * pow(sin(t * 1.3 + i * 2.1), 2))));
      }
    }
    for (var i = 0; i < 3; i++) {
      _pic(c, 'cloud', Offset((i * 150 + t * (5 + i * 2)) % (w + 90) - 45, 18 + i * 13), 46 - i * 8, alpha: .75 * (1 - e * .85));
    }
    _hill(c, s, _mix3(0xFF4F9D6A, 0xFF8A4A5E, 0xFF141C46, e), (x) => h - 14 - 7 * sin(x * .018) - 3 * sin(x * .0486));
    _hill(c, s, _mix3(0xFF2F7D50, 0xFF5C2F4E, 0xFF0B1130, e), (x) => h - 7 - 7 * sin(x * .026 + 2) - 3 * sin(x * .07));
    final at = Offset(x, h / 2 - 3 * sin(k * pi));
    _glow(c, at, 58, Color.lerp(const Color(0xBFBECDFF), const Color(0xBFFFC86E), day)!);
    c.drawCircle(at, 26, Paint()..shader = ui.Gradient.radial(at - const Offset(7, 9), 34, [_mix(0xFFF4F4FF, 0xFFFFF6CF, day), _mix(0xFFC9D0EA, 0xFFFFB636, day)]));
    final spot = Paint()..color = const Color(0xFF7F89B5).withValues(alpha: (1 - day) * .35);
    for (final (dx, dy, r) in const [(-8.0, -4.0, 6.0), (7.0, 6.0, 8.0), (5.0, -12.0, 4.0), (-9.0, 12.0, 4.0)]) {
      c.drawCircle(at + Offset(dx, dy), r, spot);
    }
  }

  void _road(Canvas c, Size s, double k, double t, double v) {
    final w = s.width, h = s.height, e = _ease(k);
    _back(c, s, _mix(0xFF5BA9D9, 0xFF17254F, e), _mix(0xFFCDEBD9, 0xFF56507C, e));
    _hill(c, s, _mix(0xFF8FCFA3, 0xFF39466F, e), (x) => h - 27 - 8 * sin(x * .014 + k * 2.2));
    _hill(c, s, _mix(0xFF5FB37C, 0xFF26335A, e), (x) => h - 20 - 8 * sin(x * .024 + 2 + k * 4.4));
    c.drawRect(Rect.fromLTWH(0, h - 17, w, 17), Paint()..color = _mix(0xFF3C4A45, 0xFF1A2030, e));
    final span = (w / 34).ceil() * 34 + 34.0;
    for (var i = 0; i * 34 < span; i++) {
      c.drawRect(Rect.fromLTWH((i * 34 - k * w * 1.4 - t * 5) % span - 20, h - 9.5, 16, 2.4), _white(.69));
    }
    final home = w - 46;
    _glow(c, Offset(home + 6, h / 2 + 4), 54, const Color(0xFFFFCD69).withValues(alpha: .8 * _in((k - .35) / .6)));
    _pic(c, 'house', Offset(home, h / 2 - 3), 58);
    final lit = _in((k - .45) / .45);
    if (lit > 0) {
      final win = Rect.fromLTWH(home + 4.5, h / 2 + .5, 14, 11);
      _glow(c, win.center, 18, const Color(0xFFFFC23C).withValues(alpha: .55 * lit));
      c.drawRRect(RRect.fromRectAndRadius(win, const Radius.circular(2)), Paint()..color = const Color(0xFFFFD76A).withValues(alpha: lit));
    }
    final x = h / 2 + (home - 46 - h / 2) * k;
    for (var i = 0; i < 4; i++) {
      final q = (t * .7 + i * .25) % 1;
      c.drawCircle(Offset(x - 25 - q * 24, h - 19 - q * 9), 2 + q * 6, _white((1 - q) * .5 * _in(v * 3 + .25)));
    }
    final beam = Path()
      ..moveTo(x + 20, h / 2 + 2)
      ..lineTo(x + 78, h / 2 - 9)
      ..lineTo(x + 78, h - 10)
      ..close();
    c.drawPath(beam, Paint()..shader = ui.Gradient.linear(Offset(x + 20, 0), Offset(x + 78, 0), [const Color(0xFFFFF0AA).withValues(alpha: .7 * e), const Color(0x00FFF0AA)]));
    _pic(c, 'scooter', Offset(x, h / 2 - 1 + sin(t * 2.2) * .7 + sin(t * 20) * .9 * v), 54, flip: true, turn: -v * .05);
  }

  void _plane(Canvas c, Size s, double k, double x, double t) {
    final w = s.width, h = s.height;
    double arc(double z) => h / 2 - 13 * sin(_in(z) * pi);
    _back(c, s, const Color(0xFF0EA768), const Color(0xFF1F9FD8), down: false);
    for (var i = 0; i < 5; i++) {
      _pic(c, 'cloud', Offset(w - (i * 97 + t * (9 + i * 3) + k * (160 + i * 70)) % (w + 120) + 50, 12 + (i * 29) % 50), 34 + (i % 3) * 14, alpha: .5 + .1 * (i % 3));
    }
    if (k > 0) {
      for (var i = 0; i < 34; i++) {
        final q = i / 34, a = h / 2 - 20 + (x - 18 - h / 2 + 20) * q;
        c.drawCircle(Offset(a, arc((a - h / 2) / (w - h)) + 2), 2 + (1 - q) * 4.5 + sin(i * 1.7 + t * 2) * .7, _white(q * q * .85 * _in(k * 8)));
      }
    }
    final at = Offset(x, arc(k) + sin(t * 1.5) * 1.6);
    c.drawCircle(at, 29, _white(.22));
    _pic(c, 'plane', at, 54, turn: pi / 4 - cos(k * pi) * .22 * _in(k * 6) * _in((1 - k) * 6));
  }

  void _liquid(Canvas c, Size s, double k, double x, double t, double v) {
    final w = s.width, h = s.height;
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF12201A));
    _glow(c, Offset(x, h / 2), 70, const Color(0x5522D3A5));
    // Аяғында бәрі толады, оң жақ шеті қараңғы қалмайды
    final full = _ease(_in((k - .85) / .15)) * h;
    final p = Path()..moveTo(0, 0);
    for (var i = 0; i <= 20; i++) {
      final y = i / 20 * h, d = (y - h / 2) / (h / 2);
      p.lineTo(x + full + (sqrt(max(0, 1 - d * d)) * (34 + v * 30) - 10) * (.35 + .65 * _in(k * 5)) + sin(y * .13 + t * 2.1) * 3.2 + sin(y * .21 - t * 1.5) * 2, y);
    }
    p
      ..lineTo(0, h)
      ..close();
    c.drawPath(
        p,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(w, h), const [Color(0xFF0EA768), Color(0xFF22D3A5), Color(0xFF46B8FF), Color(0xFF0EA768)],
              [0, .33 + .08 * sin(t * .8 + 1), .67 + .08 * sin(t * .8 + 2), 1]));
    for (var i = 0; i < 9; i++) {
      final q = (t * .12 + i * .111) % 1;
      c.drawCircle(Offset(q * x, h / 2 + sin(i * 2.3 + t) * 20), 2 + (i % 3) * 1.6, _white(.35 * sin(q * pi)));
    }
    final a = 1 + _in(v * 1.3) * .34;
    c.save();
    c.translate(x, h / 2);
    c.save();
    c.scale(a, 1 / pow(a, .6));
    c.drawCircle(Offset.zero, 27, Paint()..color = Colors.white);
    c.restore();
    // Жебе соңында белгіге (✓) айналады
    final d = _ease(_in((k - .85) / .15));
    double at(double from, double to) => from + (to - from) * d;
    c.drawPath(
        Path()
          ..moveTo(-at(4, 9), at(-8, 1))
          ..lineTo(at(4, -3), at(0, 7))
          ..lineTo(at(-4, 9), at(8, -7)),
        Paint()
          ..color = const Color(0xFF0B8F59)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    c.restore();
  }

  @override
  bool shouldRepaint(ByePainter o) => o.kind != kind;
}
