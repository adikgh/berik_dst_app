import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../look.dart';
import 'fa.dart';

class BarItem {
  final String label;
  final IconData icon;
  final int badge;
  const BarItem(this.label, this.icon, [this.badge = 0]);
}

/// Төменгі шыны мәзір. iOS 26-да жүйенің өз мәзірі (Liquid Glass, ios/Runner/GlassBar.swift),
/// ескі iOS пен Android-та соған ұқсас бұлыңғыр шыны.
class GlassBar extends StatelessWidget {
  /// iOS 26 және одан жаңа ма (main-де бір рет анықталады)
  static bool native = false;

  final List<BarItem> items;
  final int index;
  final ValueChanged<int> onTap;

  /// Төмен сырғытқанда кішірейген күйі
  final bool mini;
  const GlassBar({super.key, required this.items, required this.index, required this.onTap, this.mini = false});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    if (native) return SizedBox(height: 50 + bottom, child: _NativeBar(items: items, index: index, onTap: onTap, mini: mini));
    // Вебтегідей (berik_mobile.css): кішірейгенде енсіз, жазуы жоқ, тек белгілері қалады
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, bottom > 0 ? bottom - 6 : 12),
      child: LayoutBuilder(builder: (_, box) => Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          width: (box.maxWidth > 460 ? 460 : box.maxWidth) * (mini ? .68 : 1),
          height: mini ? 46 : 64,
          child: _bar(),
        ),
      )),
    );
  }

  Widget _bar() {
    return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 28, offset: Offset(0, 8))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: Colors.white.withValues(alpha: lerpDouble(.75, .1, Look.i.k)!)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(Colors.white.withValues(alpha: .72), const Color(0xB3222A26), Look.i.k)!, Color.lerp(Colors.white.withValues(alpha: .5), const Color(0x99161B18), Look.i.k)!],
                ),
              ),
              child: Stack(children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(items.length < 2 ? 0 : index / (items.length - 1) * 2 - 1, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / items.length,
                    heightFactor: 1,
                    child: DecoratedBox(decoration: BoxDecoration(color: Color.lerp(const Color(0x14000000), const Color(0x24FFFFFF), Look.i.k), borderRadius: BorderRadius.circular(28))),
                  ),
                ),
                Row(children: [for (var i = 0; i < items.length; i++) Expanded(child: _item(i))]),
              ]),
            ),
          ),
        ),
    );
  }

  Widget _item(int i) {
    final t = items[i];
    final on = i == index;
    final c = on ? kGreenInk : kInk;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap(i);
        },
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Badge(isLabelVisible: t.badge > 0, backgroundColor: const Color(0xFFE74C3C), textColor: Colors.white, offset: const Offset(10, -5), label: Text('${t.badge}'), child: Ico(t.icon, size: 21, color: c)),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            child: mini
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(3, 5, 3, 0),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(t.label, maxLines: 1, style: TextStyle(fontSize: 11, height: 1.27, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: c))),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _NativeBar extends StatefulWidget {
  final List<BarItem> items;
  final int index;
  final ValueChanged<int> onTap;
  final bool mini;
  const _NativeBar({required this.items, required this.index, required this.onTap, required this.mini});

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
      };

  @override
  void didUpdateWidget(_NativeBar old) {
    super.didUpdateWidget(old);
    if (old.mini != widget.mini) _ch?.invokeMethod('mini', widget.mini);
    if (old.items != widget.items || old.index != widget.index) _ch?.invokeMethod('set', _data);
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
              if (c.method == 'tap' && mounted) widget.onTap(c.arguments as int);
            })
            ..invokeMethod('set', _data);
        },
      );
}

/// Тізімдердің шеті: астында шыны мәзір тұрғандықтан соңғы жол көрініп тұруы керек
EdgeInsets listPad(BuildContext context, {double all = 12}) => EdgeInsets.fromLTRB(all, all, all, all + MediaQuery.paddingOf(context).bottom);
