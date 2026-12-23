import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../t.dart';
import 'order_card.dart';
import 'fa.dart';

/// Түстер веб-админканікі: assets/css/berik_admin.css (--bp-*)
const kBg = Color(0xFFF6F7F5);
const kLine = Color(0xFFE6E8E4);
const kPill = Color(0xFFF1F3F0);
const kInk = Color(0xFF1C1F1D);
const kText2 = Color(0xFF545A56);
const kMuted = Color(0xFF767C78);
const kGreenH = Color(0xFF0C8F59);
const kGreenInk = Color(0xFF08794B);
const kGreenBg = Color(0xFFE3F5EC);
const kRed = Color(0xFFDC2626);
const kRedBg = Color(0xFFFDECED);
const kAmber = Color(0xFF9A5B00);
const kBlue = Color(0xFF1F75A8);

/// Беттің ішкі мәзірі, вебтегідей екі түрі бар: тапсырыс беттерінде сұр жолақ пен ақ белгі (dist.css .bp_tabs),
/// қалғанында ақ жолақ пен ашық жасыл белгі (Статистикадағы Күн | Апта | Ай | Жыл).
class SubMenu extends StatelessWidget {
  final List<(String, int)> items;
  final int index;
  final ValueChanged<int> onTap;
  final bool gray;
  const SubMenu(this.items, this.index, this.onTap, {super.key, this.gray = false});

  @override
  Widget build(BuildContext context) {
    final n = items.length;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: gray ? const Color(0xFFF2F5F8) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: gray ? null : Border.all(color: kLine),
      ),
      child: Stack(children: [
        AnimatedAlign(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment(n < 2 ? 0 : index / (n - 1) * 2 - 1, 0),
          child: FractionallySizedBox(
            widthFactor: 1 / n,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: gray ? Colors.white : kGreenBg,
                borderRadius: BorderRadius.circular(9),
                boxShadow: gray ? const [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))] : null,
              ),
            ),
          ),
        ),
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
                Text(text, maxLines: 1, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? kGreenH : kText2)),
                if (cnt > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 5),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: on ? kGreen : const Color(0xFFCDD3CE), borderRadius: BorderRadius.circular(10)),
                    child: Text('$cnt', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: on ? Colors.white : kInk)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Тапсырыс беттерінің басы, вебтегідей: ақ жолақ, «Тапсырыс саны», астында табтары. Тізіммен бірге жоғары кетеді
class HeadPanel extends StatelessWidget {
  final int count;
  final Widget? tabs;

  /// Санның қасындағы батырма (Кухнядағы дыбыс)
  final Widget? side;
  final List<Widget> below;
  const HeadPanel({super.key, required this.count, this.tabs, this.side, this.below = const []});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: const BoxDecoration(color: Colors.white, border: Border.symmetric(horizontal: BorderSide(color: kLine))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: kGreenBg, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(tw('Тапсырыс саны', 'Кол-во заказов', 'Orders', 'Buyurtmalar soni', 'Буйрутма саны'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGreen)),
                Text('$count', style: const TextStyle(fontSize: 22, height: 1.15, fontWeight: FontWeight.w600, color: kGreen)),
              ]),
            ),
            const Spacer(),
            if (side != null) side!,
          ]),
          if (tabs != null) ...[const SizedBox(height: 14), tabs!],
          for (final w in below) ...[const SizedBox(height: 12), w],
        ]),
      );
}

/// Шағын төртбұрыш иконка батырма (вебтегі статус тарихы, дыбыс, қоңырау)
class IconBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color bg;
  final Color color;
  final Color? line;
  final double size;
  const IconBtn(this.icon, this.label, this.onTap, {super.key, this.bg = kPill, this.color = kInk, this.line, this.size = 44});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: line == null ? BorderSide.none : BorderSide(color: line!)),
          child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: SizedBox(width: size, height: size, child: Center(child: Ico(icon, size: 18, color: color)))),
        ),
      );
}

/// Оңға сырғытып орындайтын батырма: абайсызда басылмайды
class SwipeButton extends StatefulWidget {
  final String text;

  /// Тұтқадағы сурет; сырғытқанда қол бұлғайды
  final String img;
  final Color color;

  /// Жүріп жатқан қадам; null болса дайын тұр
  final String? step;
  final VoidCallback? onDone;
  const SwipeButton({super.key, required this.text, required this.img, required this.onDone, this.step, this.color = kGreen});

  @override
  State<SwipeButton> createState() => _SwipeButtonState();
}

class _SwipeButtonState extends State<SwipeButton> with TickerProviderStateMixin {
  static const _h = 68.0;
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  /// Тұрған кездегі қозғалыс: жазудан жарық өтеді, қол анда-санда бұлғайды
  late final _live = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  bool get _on => widget.onDone != null && widget.step == null;

  void _run() {
    final go = _on && !MediaQuery.disableAnimationsOf(context);
    if (go && !_live.isAnimating) _live.repeat();
    if (!go && _live.isAnimating) _live.reset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(SwipeButton old) {
    super.didUpdateWidget(old);
    _run();
    // Іс бітті не тоқтады: тұтқа орнына қайтады
    if (old.step != null && widget.step == null) _back();
  }

  @override
  void dispose() {
    _c.dispose();
    _live.dispose();
    super.dispose();
  }

  /// Жазу үстінен солдан оңға өтетін жарық, iPhone-ның бұрынғы «slide to unlock» жазуындай
  Widget _shine(Widget child) => AnimatedBuilder(
        animation: _live,
        child: child,
        builder: (_, child) {
          if (!_live.isAnimating) return child!;
          final x = -1.8 + 3.6 * Curves.easeInOut.transform((_live.value / .7).clamp(0, 1));
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(x - .7, -.25),
              end: Alignment(x + .7, .25),
              colors: const [Color(0x8CFFFFFF), Colors.white, Color(0x8CFFFFFF)],
            ).createShader(r),
            child: child,
          );
        },
      );

  double get _angle {
    if (_c.value > .01) return math.sin(_c.value.clamp(0, 1) * math.pi * 5) * .32;
    final t = ((_live.value - .62) / .3).clamp(0.0, 1.0);
    return math.sin(t * math.pi * 4) * .24 * math.sin(t * math.pi);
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
                            Flexible(child: Text(widget.step!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white))),
                          ])
                        : Opacity(
                            opacity: (1 - _c.value * 1.6).clamp(0, 1),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _shine(Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(widget.text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
                                const SizedBox(width: 10),
                                const Ico(Far.angleDoubleRight, color: Colors.white),
                              ])),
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
                      child: Center(
                        child: AnimatedBuilder(
                          animation: _live,
                          builder: (_, child) => Transform.rotate(angle: _angle, alignment: const Alignment(.4, .8), child: child),
                          child: Image.asset(widget.img, width: 40, height: 40, opacity: AlwaysStoppedAnimation(widget.onDone == null ? .45 : 1)),
                        ),
                      ),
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

  /// Вебтің «Тағы» терезесіндегідей төртбұрыш
  final bool square;
  const Avatar(this.name, {super.key, this.img = '', this.size = 56, this.square = false});

  @override
  Widget build(BuildContext context) {
    final n = name.trim();
    final src = Api.i.img(img);
    final letter = Center(
      child: Text(n.isEmpty ? '?' : n.substring(0, 1).toUpperCase(), style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w600, color: kGreenInk)),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: square ? kPill : kGreenBg, borderRadius: BorderRadius.circular(square ? 12 : size / 2)),
      child: src.isEmpty ? letter : Image.network(src, fit: BoxFit.cover, errorBuilder: (_, __, ___) => letter, frameBuilder: (_, w, f, s) => f == null && !s ? letter : w),
    );
  }
}

/// Астынан шығатын терезе (барлық терезе осы стильде)
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [const Grab(), Flexible(child: builder(ctx))]),
    );

/// Терезенің үстіндегі тұтқа
class Grab extends StatelessWidget {
  const Grab({super.key});
  @override
  Widget build(BuildContext context) => Container(width: 40, height: 5, margin: const EdgeInsets.fromLTRB(0, 10, 0, 12), decoration: BoxDecoration(color: const Color(0xFFD8DCE3), borderRadius: BorderRadius.circular(5)));
}

/// Сұрақ терезесі: жоғарғысы негізгі батырма, астындағысы бас тарту
Future<bool> askSheet(BuildContext context, {required String title, String text = '', required String ok, String? no, bool danger = false}) async =>
    await showSheet<bool>(
      context,
      (ctx) => SheetBox(title: title, children: [
        if (text.isNotEmpty) ...[Text(text, style: const TextStyle(fontSize: 15, height: 1.4, color: kText2)), const SizedBox(height: 18)],
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52), backgroundColor: danger ? kRed : null),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 6),
        TextButton(style: TextButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: kText2), onPressed: () => Navigator.pop(ctx, false), child: Text(no ?? tw('Болдырмау', 'Отмена', 'Cancel', 'Bekor qilish', 'Жокко чыгаруу'))),
      ]),
    ) ??
    false;
