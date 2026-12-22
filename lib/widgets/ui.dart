import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../t.dart';
import 'order_card.dart';

const kInk = Color(0xFF1C1F1D);
const kRed = Color(0xFFC93A3A);
const kAmber = Color(0xFF9A5B00);

/// Беттің ішкі мәзірі: астыңғы шыны мәзірдің кіші інісі. Барлық бетте осы біреуі.
/// [pos] берілсе, таңдау саусақпен бірге сырғиды (TabBarView).
class SubMenu extends StatelessWidget {
  final List<(String, int)> items;
  final int index;
  final ValueChanged<int> onTap;
  final double? pos;

  /// Екінші деңгей: бір бетте екі мәзір қабаттасса, төменгісі жеңіл көрінеді
  final bool light;
  const SubMenu(this.items, this.index, this.onTap, {super.key, this.pos, this.light = false});

  @override
  Widget build(BuildContext context) {
    final n = items.length;
    final at = Alignment(n < 2 ? 0 : (pos ?? index) / (n - 1) * 2 - 1, 0);
    final r = BorderRadius.circular(22);
    final pill = FractionallySizedBox(
      widthFactor: 1 / n,
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: light ? const Color(0xFFE3F4EC) : Colors.white,
          borderRadius: r,
          boxShadow: light ? null : const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 2))],
        ),
      ),
    );
    return Container(
      height: light ? 40 : 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: light ? Colors.transparent : const Color(0xFFE9ECE9), borderRadius: r),
      child: Stack(children: [
        pos != null ? Align(alignment: at, child: pill) : AnimatedAlign(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, alignment: at, child: pill),
        Row(children: [for (var i = 0; i < n; i++) Expanded(child: _item(i))]),
      ]),
    );
  }

  Widget _item(int i) {
    final on = i == index;
    final (text, cnt) = items[i];
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!on) HapticFeedback.selectionClick();
          onTap(i);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(text, maxLines: 1, style: TextStyle(fontSize: 14, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? const Color(0xFF08794B) : const Color(0xFF545A56))),
                if (cnt > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 5),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: on ? kGreen : const Color(0xFFCDD3CE), borderRadius: BorderRadius.circular(10)),
                    child: Text('$cnt', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: on ? Colors.white : kInk)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// SubMenu DefaultTabController-мен: бетті сырғытса, мәзір де бірге жылжиды
class SubTabs extends StatelessWidget implements PreferredSizeWidget {
  final List<(String, int)> items;
  final bool light;
  const SubTabs(this.items, {super.key, this.light = false});

  @override
  Size get preferredSize => Size.fromHeight(light ? 48 : 56);

  @override
  Widget build(BuildContext context) {
    final c = DefaultTabController.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, light ? 8 : 12),
      child: AnimatedBuilder(
        animation: c.animation!,
        builder: (_, __) => SubMenu(items, c.animation!.value.round(), c.animateTo, pos: c.animation!.value, light: light),
      ),
    );
  }
}

/// Оңға сырғытып орындайтын батырма: абайсызда басылмайды
class SwipeButton extends StatefulWidget {
  final String text;
  final IconData icon;
  final Color color;

  /// Жүріп жатқан қадам; null болса дайын тұр
  final String? step;
  final VoidCallback? onDone;
  const SwipeButton({super.key, required this.text, required this.icon, required this.onDone, this.step, this.color = kGreen});

  @override
  State<SwipeButton> createState() => _SwipeButtonState();
}

class _SwipeButtonState extends State<SwipeButton> with SingleTickerProviderStateMixin {
  static const _h = 68.0;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  bool get _on => widget.onDone != null && widget.step == null;

  @override
  void didUpdateWidget(SwipeButton old) {
    super.didUpdateWidget(old);
    // Іс бітті не тоқтады: тұтқа орнына қайтады
    if (old.step != null && widget.step == null) _back();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _back() => _c.animateTo(0, curve: Curves.easeOutBack);

  void _end() {
    if (_c.value < .82) return _back();
    _c.animateTo(1, duration: const Duration(milliseconds: 120));
    HapticFeedback.mediumImpact();
    widget.onDone?.call();
    // onDone қадам бастамаса (қате бірден шықса), тұтқа тұрып қалмасын
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted && widget.step == null) _back();
    });
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.onDone == null ? const Color(0xFFB9C1BB) : widget.color;
    return Semantics(
      button: true,
      enabled: _on,
      label: widget.text,
      onTap: _on ? widget.onDone : null,
      excludeSemantics: true,
      child: LayoutBuilder(builder: (_, box) {
        final way = box.maxWidth - _h;
        return GestureDetector(
          onHorizontalDragStart: _on ? (_) => _c.stop() : null,
          onHorizontalDragUpdate: _on ? (d) => _c.value += d.delta.dx / way : null,
          onHorizontalDragEnd: _on ? (_) => _end() : null,
          onHorizontalDragCancel: _on ? _back : null,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => Container(
              height: _h,
              decoration: BoxDecoration(color: base, borderRadius: BorderRadius.circular(_h / 2)),
              child: Stack(children: [
                Positioned.fill(
                  left: widget.step == null ? _h : 24,
                  right: 24,
                  child: Center(
                    child: widget.step != null
                        ? Row(mainAxisSize: MainAxisSize.min, children: [
                            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                            const SizedBox(width: 12),
                            Flexible(child: Text(widget.step!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white))),
                          ])
                        : Opacity(
                            opacity: (1 - _c.value * 1.6).clamp(0, 1),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(widget.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                                const SizedBox(width: 10),
                                const Icon(Icons.keyboard_double_arrow_right, color: Color(0xB3FFFFFF)),
                              ]),
                            ),
                          ),
                  ),
                ),
                if (widget.step == null)
                  Positioned(
                    left: _c.value.clamp(0, 1) * way,
                    top: 0,
                    child: Container(
                      width: _h - 12,
                      height: _h - 12,
                      margin: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Icon(widget.icon, color: base, size: 28),
                    ),
                  ),
              ]),
            ),
          ),
        );
      }),
    );
  }
}

/// Адамның суреті; сурет жоқ не ашылмаса, атының бірінші әрпі
class Avatar extends StatelessWidget {
  final String name;
  final String img;
  final double size;
  const Avatar(this.name, {super.key, this.img = '', this.size = 56});

  @override
  Widget build(BuildContext context) {
    final n = name.trim();
    final src = Api.i.img(img);
    final letter = Center(
      child: Text(n.isEmpty ? '?' : n.substring(0, 1).toUpperCase(), style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w800, color: const Color(0xFF08794B))),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(color: Color(0xFFDDF2E8), shape: BoxShape.circle),
      child: src.isEmpty ? letter : Image.network(src, fit: BoxFit.cover, errorBuilder: (_, __, ___) => letter, frameBuilder: (_, w, f, s) => f == null && !s ? letter : w),
    );
  }
}

/// Астынан шығатын терезе (барлық терезе осы стильде)
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(context: context, isScrollControlled: true, showDragHandle: true, useSafeArea: true, backgroundColor: Colors.white, builder: builder);

/// Сұрақ терезесі: жоғарғысы негізгі батырма, астындағысы бас тарту
Future<bool> askSheet(BuildContext context, {required String title, String text = '', required String ok, String? no, bool danger = false}) async =>
    await showSheet<bool>(
      context,
      (ctx) => SheetBox(title: title, children: [
        if (text.isNotEmpty) ...[Text(text, style: const TextStyle(fontSize: 15, height: 1.4, color: Color(0xFF545A56))), const SizedBox(height: 18)],
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52), backgroundColor: danger ? kRed : null),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 6),
        TextButton(style: TextButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: const Color(0xFF545A56)), onPressed: () => Navigator.pop(ctx, false), child: Text(no ?? tw('Болдырмау', 'Отмена'))),
      ]),
    ) ??
    false;
