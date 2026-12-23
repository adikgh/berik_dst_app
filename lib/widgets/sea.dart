import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Бастау бетінің тірі фоны: теңізде күн шығады (shaders/sea.frag). Аз нүктемен салынып, экранға үлкейтіледі:
/// су мен бұлт жұмсақ болғандықтан айырмасы көрінбейді, телефон қызбайды.
class Sea extends StatefulWidget {
  /// Батырма қанша тартылды, 0..1
  final Animation<double> pull;

  /// Батырманың тынысы, 0..1
  final double Function() breath;

  /// Күн қай биіктікке көтеріледі: 0 экранның төбесі, 1 асты
  final double top;
  const Sea({super.key, required this.pull, required this.breath, required this.top});

  @override
  State<Sea> createState() => _SeaState();
}

class _SeaState extends State<Sea> with SingleTickerProviderStateMixin {
  static ui.FragmentProgram? _prog;
  static const _scale = .8;

  ui.FragmentShader? _sh;
  final _img = ValueNotifier<ui.Image?>(null);
  late final _tick = createTicker(_frame);
  Duration _last = Duration.zero;
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _prog ??= await ui.FragmentProgram.fromAsset('shaders/sea.frag');
    } catch (_) {
      return; // көрініс ашылмаса, астындағы бояу қалады
    }
    if (!mounted) return;
    _sh = _prog!.fragmentShader();
    _tick.start();
  }

  void _frame(Duration d) {
    // Су баяу, секундына 30 сурет жетеді
    if (_size.isEmpty || (_img.value != null && d - _last < const Duration(milliseconds: 30))) return;
    _last = d;
    final w = (_size.width * _scale).ceil(), h = (_size.height * _scale).ceil();
    final sh = _sh!
      ..setFloat(0, w.toDouble())
      ..setFloat(1, h.toDouble())
      ..setFloat(2, 20 + d.inMicroseconds / 1e6)
      ..setFloat(3, widget.pull.value.clamp(0.0, 1.0))
      ..setFloat(4, widget.breath())
      ..setFloat(5, (.60 - widget.top) / .86 + .035);
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..shader = sh);
    final pic = rec.endRecording();
    final old = _img.value;
    _img.value = pic.toImageSync(w, h);
    pic.dispose();
    old?.dispose();
  }

  @override
  void dispose() {
    _tick.dispose();
    _img.value?.dispose();
    _img.dispose();
    _sh?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        _size = box.biggest;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF575A86), Color(0xFFB18499), Color(0xFFE0AE78), Color(0xFF6A6470), Color(0xFF1C3F4B)], stops: [0, .34, .60, .64, 1]),
          ),
          child: ValueListenableBuilder(
            valueListenable: _img,
            builder: (_, img, __) => AnimatedOpacity(
              opacity: img == null ? 0 : 1,
              duration: const Duration(milliseconds: 700),
              child: RepaintBoundary(child: CustomPaint(size: _size, painter: _Paint(img))),
            ),
          ),
        );
      });
}

class _Paint extends CustomPainter {
  final ui.Image? img;
  const _Paint(this.img);

  @override
  void paint(Canvas canvas, Size size) {
    final i = img;
    if (i == null) return;
    canvas.drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_Paint o) => o.img != img;
}
