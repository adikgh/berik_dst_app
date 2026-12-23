import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../look.dart';
import '../t.dart';
import 'fa.dart';

class BarItem {
  final String label;
  final IconData icon;
  final int badge;
  const BarItem(this.label, this.icon, [this.badge = 0]);
}

/// Вебтің серіппелі қозғалысы (berik_mobile.css --bm-ease)
const barEase = Cubic(.3, 1.25, .45, 1);

/// Төменгі шыны мәзір. iOS 26-да жүйенің өз мәзірі (Liquid Glass, ios/Runner/GlassBar.swift),
/// ескі iOS пен Android-та вебтің өз түрі (berik_adm: assets/css/berik_mobile.css .bm_nav).
class GlassBar extends StatelessWidget {
  /// iOS 26 және одан жаңа ма (main-де бір рет анықталады)
  static bool native = false;
  final int variant;

  final List<BarItem> items;
  final int index;
  final ValueChanged<int> onTap;

  /// Төмен сырғытқанда кішірейген күйі
  final bool mini;

  /// Ортадағы жасыл «+» (вебтегідей). null болса жоқ
  final VoidCallback? onPlus;

  /// «+» тізімі ашық: «×» болып бұрылып тұрады
  final bool plusOpen;
  const GlassBar({super.key, required this.items, required this.index, required this.onTap, this.mini = false, this.onPlus, this.plusOpen = false, this.variant = 1});

  /// «+» мәзірден қанша биік шығып тұрады
  static const rise = 14.0;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    if (native) {
      return SizedBox(height: 50 + bottom + (onPlus == null ? 0 : rise), child: _NativeBar(items: items, index: index, onTap: onTap, mini: mini, onPlus: onPlus, plusOpen: plusOpen, variant: variant));
    }
    // Кішірейгенде енсіз, жазуы жоқ, тек белгілері қалады
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottom > 18 ? bottom - 6 : 12),
      child: LayoutBuilder(builder: (context, box) {
        final full = math.min(460.0, box.maxWidth);
        return Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: mini ? 1 : 0),
            duration: const Duration(milliseconds: 380),
            curve: barEase,
            builder: (context, k, _) => _bar(context, full, k),
          ),
        );
      }),
    );
  }

  /// k: 0 қалыпты, 1 кішірейген
  Widget _bar(BuildContext context, double full, double k) {
    final plus = onPlus != null;
    final h = lerpDouble(64, 46, k)!, w = full * lerpDouble(1, plus ? .76 : .68, k)!;
    final p = plus ? lerpDouble(58, 46, k)! : 0.0, up = plus ? lerpDouble(rise, 9, k)! : 0.0;
    // Әр батырманың ені жазуына қарай, вебтегідей: бос орын бәріне тең бөлінеді
    final halves = plus ? [(0, items.length ~/ 2), (items.length ~/ 2, items.length)] : [(0, items.length)];
    final side = (w - p) / halves.length - 8, at = <(double, double)>[];
    var size = 11.0;
    List<double> measure() => [for (final t in items) _textWidth(context, t.label, size)];
    var tw = measure();
    final wide = (full - (plus ? 58 : 0)) / halves.length - 8;
    double room() => [for (final (a, b) in halves) (wide - tw.sublist(a, b).fold(0.0, (s, x) => s + x)) / (b - a) / 2].reduce(math.min);
    while (size > 8 && room() < 4) {
      size -= .25;
      tw = measure();
    }
    for (final (n, (a, b)) in halves.indexed) {
      final free = (wide - tw.sublist(a, b).fold(0.0, (s, x) => s + x)) / (b - a);
      var x = 4 + n * (side + 8 + p);
      for (var i = a; i < b; i++) {
        final iw = (tw[i] + free) / wide * side;
        at.add((x, iw));
        x += iw;
      }
    }
    final on = index >= 0 && index < at.length ? at[index] : null;
    final d = Look.i.k;
    return SizedBox(
      width: w,
      height: h + up,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: h,
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(32), boxShadow: const [
              BoxShadow(color: Color(0x291C1F1D), blurRadius: 30, offset: Offset(0, 10)),
              BoxShadow(color: Color(0x121C1F1D), blurRadius: 4, offset: Offset(0, 1)),
            ]),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: Color.lerp(const Color(0xCCFFFFFF), const Color(0x2EFFFFFF), d)!),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(const Color(0xCCFFFFFF), const Color(0xB3222A26), d)!, Color.lerp(const Color(0xB8FFFFFF), const Color(0x99161B18), d)!],
                    ),
                  ),
                  child: Stack(children: [
                    if (on != null)
                      TweenAnimationBuilder<Offset>(
                        tween: Tween(end: Offset(on.$1, on.$2)),
                        duration: Duration(milliseconds: k > 0 && k < 1 ? 0 : 380),
                        curve: barEase,
                        builder: (_, v, __) => Positioned(
                          left: v.dx,
                          width: v.dy,
                          top: 4,
                          bottom: 4,
                          child: DecoratedBox(decoration: BoxDecoration(color: Color.lerp(const Color(0x161C1F1D), const Color(0x24FFFFFF), d), borderRadius: BorderRadius.circular(28))),
                        ),
                      ),
                    for (final (i, r) in at.indexed) Positioned(left: r.$1, width: r.$2, top: 0, bottom: 0, child: _item(i, size, k)),
                  ]),
                ),
              ),
            ),
          ),
        ),
        if (plus) Positioned(left: (w - p) / 2, top: (h - p) / 2, width: p, height: p, child: PlusButton(onTap: onPlus!, open: plusOpen)),
      ]),
    );
  }

  static double _textWidth(BuildContext context, String s, double size) {
    final p = TextPainter(text: TextSpan(text: s, style: DefaultTextStyle.of(context).style.merge(TextStyle(fontFamily: 'Nunito', fontSize: size, fontWeight: FontWeight.w600, letterSpacing: -.1))), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  Widget _item(int i, double size, double k) {
    final t = items[i], on = i == index;
    final c = on ? kGreenInk : kInk;
    final show = (1 - k).clamp(0.0, 1.0);
    return Semantics(
      button: true,
      selected: on,
      label: t.label,
      excludeSemantics: true,
      child: _Press(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap(i);
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Badge(isLabelVisible: t.badge > 0, backgroundColor: const Color(0xFFE74C3C), textColor: Colors.white, offset: const Offset(10, -5), label: Text('${t.badge}'), child: Ico(t.icon, size: 21, color: c, bold: true)),
          SizedBox(height: 5 * show),
          Opacity(
            opacity: show,
            child: SizedBox(
              height: 14 * show,
              child: OverflowBox(
                maxHeight: 14,
                maxWidth: double.infinity,
                child: Text(t.label, maxLines: 1, softWrap: false, style: TextStyle(fontSize: size, height: 1.27, letterSpacing: -.1, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: c)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Басқанда сәл кішірейеді (вебтегі :active)
class _Press extends StatefulWidget {
  final VoidCallback onTap;
  final Widget child;
  const _Press({required this.onTap, required this.child});
  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;
  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedScale(scale: _down ? .93 : 1, duration: const Duration(milliseconds: 150), child: widget.child),
      );
}

/// Жасыл «+» (вебтегі .bm_plus): жиегінде жұқа шыны жарық, арасында бір рет жай толқиды, ашылғанда «×» болып бұрылады
class PlusButton extends StatefulWidget {
  final VoidCallback onTap;
  final bool open;
  const PlusButton({super.key, required this.onTap, required this.open});
  @override
  State<PlusButton> createState() => _PlusButtonState();
}

class _PlusButtonState extends State<PlusButton> with SingleTickerProviderStateMixin {
  late final _w = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  late final Timer _t = Timer.periodic(const Duration(seconds: 9), (_) {
    if (mounted && !widget.open && !MediaQuery.disableAnimationsOf(context) && TickerMode.valuesOf(context).enabled) _w.forward(from: 0);
  });

  @override
  void initState() {
    super.initState();
    _t;
  }

  @override
  void dispose() {
    _t.cancel();
    _w.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.open ? tw('Жабу', 'Закрыть', 'Close', 'Yopish', 'Жабуу') : tw('Қосу', 'Добавить', 'Add', 'Qo‘shish', 'Кошуу'),
        excludeSemantics: true,
        child: _Press(
          onTap: () {
            HapticFeedback.lightImpact();
            widget.onTap();
          },
          child: Stack(fit: StackFit.expand, children: [
            CustomPaint(painter: _Blob(_w)),
            AnimatedRotation(
              turns: widget.open ? 135 / 360 : 0,
              duration: const Duration(milliseconds: 420),
              curve: barEase,
              child: const FractionallySizedBox(widthFactor: .38, heightFactor: .38, child: CustomPaint(painter: _Cross())),
            ),
          ]),
        ),
      );
}

class _Cross extends CustomPainter {
  const _Cross();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = s.width * .09
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s.width / 2, s.height * .06), Offset(s.width / 2, s.height * .94), p);
    canvas.drawLine(Offset(s.width * .06, s.height / 2), Offset(s.width * .94, s.height / 2), p);
  }

  @override
  bool shouldRepaint(_Cross o) => false;
}

class _Blob extends CustomPainter {
  final Animation<double> t;
  _Blob(this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2, c = s.center(Offset.zero), x = t.value;
    // Толқын: шеңбердің шеті сәл ғана тербеледі, басы мен соңында нақты дөңгелек
    final a = math.sin(x * math.pi) * r * .045, path = Path();
    for (var i = 0; i <= 72; i++) {
      final q = i / 72 * 2 * math.pi;
      final k = r + (a == 0 ? 0 : a * (math.sin(2 * q + x * 7) * .6 + math.sin(3 * q - x * 9) * .4));
      final o = c + Offset(math.cos(q), math.sin(q)) * k;
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    path.close();
    canvas.drawPath(path.shift(const Offset(0, 8)), Paint()..color = const Color(0x4D08794B)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawPath(path.shift(const Offset(0, 2)), Paint()..color = const Color(0x241C1F1D)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    final box = Offset.zero & s;
    canvas.drawPath(path, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF12B271), Color(0xFF0EA768), Color(0xFF12B874)], stops: [0, .55, 1]).createShader(box));
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 // жартысы шетінен тыс қалып, қиылады
        ..shader = const SweepGradient(
          transform: GradientRotation(-math.pi / 2),
          colors: [Color(0x8CFFFFFF), Color(0xF2D6FFEC), Color(0x40A0FFD6), Color(0x0096FFD4), Color(0x8096FFD4), Color(0xF296FFD4), Color(0x4DA0FFD6), Color(0x00FFFFFF), Color(0x8CFFFFFF)],
          stops: [0, 45 / 360, 105 / 360, 150 / 360, 185 / 360, 225 / 360, 280 / 360, 325 / 360, 1],
        ).createShader(box),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Blob o) => false;
}

class _NativeBar extends StatefulWidget {
  final List<BarItem> items;
  final int index;
  final ValueChanged<int> onTap;
  final bool mini;
  final VoidCallback? onPlus;
  final bool plusOpen;
  final int variant;
  const _NativeBar({required this.variant, required this.items, required this.index, required this.onTap, required this.mini, required this.onPlus, required this.plusOpen});

  @override
  State<_NativeBar> createState() => _NativeBarState();
}

class _NativeBarState extends State<_NativeBar> {
  MethodChannel? _ch;
  bool _dark = Look.i.dark;

  @override
  void initState() {
    super.initState();
    Look.i.addListener(_look);
  }

  void _look() {
    if (_dark == Look.i.dark) return;
    _dark = Look.i.dark;
    _ch?.invokeMethod('set', _data);
  }

  Map<String, dynamic> get _data => {
        'items': [
          for (final t in widget.items) {'title': t.label, 'icon': t.icon.codePoint, 'badge': t.badge}
        ],
        'index': widget.index,
        'tint': (Look.i.dark ? const Color(0xFF3FD08F) : kGreen).toARGB32(),
        'dark': Look.i.dark,
        'variant': widget.variant,
        'plus': widget.onPlus != null,
        'open': widget.plusOpen,
        'plusLabel': widget.plusOpen ? tw('Жабу', 'Закрыть', 'Close', 'Yopish', 'Жабуу') : tw('Қосу', 'Добавить', 'Add', 'Qo‘shish', 'Кошуу'),
      };

  @override
  void didUpdateWidget(_NativeBar old) {
    super.didUpdateWidget(old);
    if (old.mini != widget.mini) _ch?.invokeMethod('mini', widget.mini);
    _ch?.invokeMethod('set', _data);
  }

  @override
  void dispose() {
    Look.i.removeListener(_look);
    _ch?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UiKitView(
        viewType: 'berik/glassbar',
        creationParams: _data,
        creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
        onPlatformViewCreated: (id) {
          _ch = MethodChannel('berik/glassbar_$id')
            ..setMethodCallHandler((c) async {
              if (!mounted) return;
              if (c.method == 'tap') widget.onTap(c.arguments as int);
              if (c.method == 'plus') widget.onPlus?.call();
            })
            ..invokeMethod('set', _data);
        },
      );
}

/// Тізімдердің шеті: астында шыны мәзір тұрғандықтан соңғы жол көрініп тұруы керек
EdgeInsets listPad(BuildContext context, {double all = 12}) => EdgeInsets.fromLTRB(all, all, all, all + MediaQuery.paddingOf(context).bottom);
