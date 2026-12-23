import 'dart:ui';

import 'package:flutter/material.dart';

import '../look.dart';
import 'fa.dart';
import 'glass_bar.dart';
import 'icons.dart';

/// Вебтегі бөлім (сервер: config/app_web.php app_web_menu)
class WebItem {
  final String key, title, sub;
  final IconData icon;
  final int badge;
  const WebItem(this.key, this.title, this.icon, {this.sub = '', this.badge = 0});

  /// null = бөлгіш сызық
  static List<WebItem?> list(Object? l) => [
        for (final x in (l as List?) ?? const [])
          x is Map ? WebItem('${x['k']}', '${x['t']}', berikIcons['${x['i']}'] ?? Fal.circle, sub: '${x['s'] ?? ''}', badge: (x['n'] as num?)?.toInt() ?? 0) : null,
      ];
}

/// Қызыл санауыш (вебтегі .bm_cnt)
class Cnt extends StatelessWidget {
  final int n;
  const Cnt(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        height: 20,
        constraints: const BoxConstraints(minWidth: 20),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(color: const Color(0xFFE74C3C), borderRadius: BorderRadius.circular(10)),
        child: Center(widthFactor: 1, child: Text('$n', style: const TextStyle(fontSize: 11, height: 1.1, fontWeight: FontWeight.w600, color: Colors.white))),
      );
}

/// Мәзірдің үстінде ашылатын терезе
class Pop {
  final String title;

  /// Бос жол = бөлгіш сызық
  final List<WebItem?> items;

  /// Қазір ашық тұрған бөлім
  final String on;

  /// «+» тізімі: астынан шығатын терезе емес, «+»-тен өсетін шыны тізім
  final bool add;
  const Pop(this.title, this.items, {this.on = '', this.add = false});
}

/// Төменгі мәзірдің терезелері, вебтегідей (.bm_pop, .bm_qa). Мәзірдің өзі үстінде ашық қалады
class PopLayer extends StatefulWidget {
  final Pop? pop;
  final ValueChanged<WebItem> onTap;
  final VoidCallback onClose;
  const PopLayer({super.key, required this.pop, required this.onTap, required this.onClose});

  @override
  State<PopLayer> createState() => _PopLayerState();
}

class _PopLayerState extends State<PopLayer> with TickerProviderStateMixin {
  // Жабылып бара жатқанда да мазмұны орнында тұрады
  Pop? _sheet, _add;
  late final _s = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), reverseDuration: const Duration(milliseconds: 240));
  late final _fade = CurvedAnimation(parent: _a, curve: const Interval(0, .48, curve: Curves.easeOut), reverseCurve: Curves.easeIn);
  late final _grow = CurvedAnimation(parent: _a, curve: barEase, reverseCurve: Curves.easeIn);
  late final _rise = CurvedAnimation(parent: _s, curve: Curves.ease);

  @override
  void didUpdateWidget(PopLayer o) {
    super.didUpdateWidget(o);
    final p = widget.pop;
    if (p != null && p.add) _add = p;
    if (p != null && !p.add) _sheet = p;
    if ((p != null && p.add) != (o.pop != null && o.pop!.add)) p != null && p.add ? _a.forward() : _a.reverse();
    if ((p != null && !p.add) != (o.pop != null && !o.pop!.add)) p != null && !p.add ? _s.forward() : _s.reverse();
  }

  @override
  void dispose() {
    for (final c in [_fade, _grow, _rise]) {
      c.dispose();
    }
    _s.dispose();
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.pop != null;
    return Stack(fit: StackFit.expand, children: [
      IgnorePointer(
        ignoring: !open,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onClose,
          child: AnimatedOpacity(opacity: open ? 1 : 0, duration: const Duration(milliseconds: 250), child: const ColoredBox(color: Color(0x6B111827))),
        ),
      ),
      if (_sheet != null)
        Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: _rise,
            child: _bottom(context, _sheet!),
            builder: (_, w) => Offstage(offstage: _s.isDismissed, child: FractionalTranslation(translation: Offset(0, 1.05 * (1 - _rise.value)), child: w)),
          ),
        ),
      if (_add != null)
        Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: _a,
            child: _quick(context, _add!),
            builder: (_, w) => Offstage(
              offstage: _a.isDismissed,
              child: Transform.scale(
                scale: .3 + .7 * _grow.value,
                alignment: const Alignment(0, 1),
                origin: const Offset(0, -30),
                child: Opacity(opacity: _fade.value.clamp(0, 1), child: w),
              ),
            ),
          ),
        ),
    ]);
  }

  /// Аналитика, Отчет: астынан шығатын тізім
  Widget _bottom(BuildContext context, Pop p) => GestureDetector(
        onVerticalDragEnd: (d) => (d.primaryVelocity ?? 0) > 200 ? widget.onClose() : null,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
          decoration: BoxDecoration(
            color: kCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 40, offset: Offset(0, -10))],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 5, margin: const EdgeInsets.symmetric(vertical: 10), decoration: BoxDecoration(color: kFaint, borderRadius: BorderRadius.circular(5))),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 0, 16, 30 + MediaQuery.paddingOf(context).bottom),
                children: [
                  Padding(padding: const EdgeInsets.fromLTRB(6, 2, 6, 10), child: Text(p.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
                  for (final x in p.items) x == null ? Container(height: 1, margin: const EdgeInsets.fromLTRB(10, 4, 10, 6), color: kLine) : Padding(padding: const EdgeInsets.only(bottom: 2), child: _row(x, x.key == p.on)),
                ],
              ),
            ),
          ]),
        ),
      );

  Widget _row(WebItem x, bool on) => Material(
        color: on ? kGreenBg : kGreenBg.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => widget.onTap(x),
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              SizedBox(width: 22, child: Center(child: Ico(x.icon, size: 19, color: kGreenH, bold: true))),
              const SizedBox(width: 12),
              Expanded(child: Text(x.title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: on ? kGreenT : kInk))),
              if (x.badge > 0) Cnt(x.badge),
            ]),
          ),
        ),
      );

  /// Вебтегі .qa_c1..qa_c4: әр істің өз түсі
  static const _colors = {
    'exp': (Color(0xFFFFF1E6), Color(0xFFE8742A)),
    'pay': (Color(0xFFE8F0FF), Color(0xFF3A6FF0)),
    'wb': (Color(0xFFE3F5EC), Color(0xFF0EA768)),
    'sh': (Color(0xFFF3ECFF), Color(0xFF8A4FE0)),
  };

  Widget _quick(BuildContext context, Pop p) {
    final d = Look.i.k, r = BorderRadius.circular(26);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 12),
      child: SizedBox(
        width: (MediaQuery.sizeOf(context).width - 28).clamp(0, 320).toDouble(),
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: r, boxShadow: const [BoxShadow(color: Color(0x3D1C1F1D), blurRadius: 48, offset: Offset(0, 18))]),
          child: ClipRRect(
            borderRadius: r,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Color.lerp(const Color(0xD6FFFFFF), const Color(0xD61C2320), d), borderRadius: r, border: Border.all(color: Color.lerp(const Color(0xB3FFFFFF), const Color(0x24FFFFFF), d)!)),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final (i, x) in p.items.whereType<WebItem>().indexed) ...[if (i > 0) const SizedBox(height: 2), _act(x, d)],
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _act(WebItem x, double d) {
    final (bg, ink) = _colors[x.key] ?? _colors['wb']!;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => widget.onTap(x),
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Color.lerp(bg, ink.withValues(alpha: .18), d), borderRadius: BorderRadius.circular(12)),
            child: Center(child: Ico(x.icon, size: 19, color: Color.lerp(ink, Color.lerp(ink, Colors.white, .35), d))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.title, style: const TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w600)),
              if (x.sub.isNotEmpty) Text(x.sub, style: TextStyle(fontSize: 13, height: 1.3, color: kMuted)),
            ]),
          ),
          const SizedBox(width: 8),
          Ico(Far.chevronRight, size: 13, color: kFaint),
        ]),
      ),
    );
  }
}
