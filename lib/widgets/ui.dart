import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../look.dart';
import '../api.dart';
import '../t.dart';
import 'order_card.dart';
import 'fa.dart';
import 'bye.dart';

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
        color: gray ? kTrack : kCard,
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
                color: gray ? kThumb : kGreenBg,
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
                    decoration: BoxDecoration(color: on ? kGreen : kFaint, borderRadius: BorderRadius.circular(10)),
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

/// Вебтегі ақ қорап: жиегі жоқ, бұрышы 14, көлеңкесі әрең байқалады. ring: таңдалған кездегі жасыл жиек
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets pad;
  final Color? color, ring;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.pad = const EdgeInsets.all(16), this.color, this.ring, this.onTap});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(color: color ?? kCard, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Color(0x0F1C1F1D), spreadRadius: 1), BoxShadow(color: Color(0x0A000000), blurRadius: 2, offset: Offset(0, 1))]),
        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(width: 2, color: ring ?? const Color(0x000C8F59))),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: Padding(padding: pad, child: child)),
        ),
      );
}

/// Бір күн, ‹ › батырмаларымен. Болашақ күн жоқ
class DayNav extends StatelessWidget {
  final String day, today;
  final ValueChanged<String> onTap;
  const DayNav({super.key, required this.day, required this.today, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = DateTime.parse(day);
    String to(int n) => ymd(DateTime(d.year, d.month, d.day + n));
    return Row(children: [
      IconBtn(Far.chevronLeft, tw('Алдыңғы күн', 'Предыдущий день', 'Previous day', 'Oldingi kun', 'Мурунку күн'), () => onTap(to(-1)), bg: kCard, line: kLine),
      Expanded(
        child: Text('${day == today ? tw('Бүгін', 'Сегодня', 'Today', 'Bugun', 'Бүгүн') : wdFull(d)}, ${dayMonth(d)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ),
      Opacity(
        opacity: day == today ? .35 : 1,
        child: IconBtn(Far.chevronRight, tw('Келесі күн', 'Следующий день', 'Next day', 'Keyingi kun', 'Кийинки күн'), day == today ? null : () => onTap(to(1)), bg: kCard, line: kLine),
      ),
    ]);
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
        decoration: BoxDecoration(color: kCard, border: Border.symmetric(horizontal: BorderSide(color: kLine))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(color: kGreenBg, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(tw('Тапсырыс саны', 'Кол-во заказов', 'Orders', 'Buyurtmalar soni', 'Буйрутма саны'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kGreenT)),
                Text('$count', style: TextStyle(fontSize: 22, height: 1.15, fontWeight: FontWeight.w600, color: kGreenT)),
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
  final Color? bg;
  final Color? color;
  final Color? line;
  final double size;
  const IconBtn(this.icon, this.label, this.onTap, {super.key, this.bg, this.color, this.line, this.size = 44});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: bg ?? kPill,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: line == null ? BorderSide.none : BorderSide(color: line!)),
          child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: SizedBox(width: size, height: size, child: Center(child: Ico(icon, size: 18, color: color ?? kInk)))),
        ),
      );
}

/// Оңға сырғытып орындайтын батырма: абайсызда басылмайды
class SwipeButton extends StatefulWidget {
  final String text;

  /// Батырманың ішіндегі тірі көрініс
  final Bye kind;

  /// Жүріп жатқан қадам; null болса дайын тұр
  final String? step;
  final VoidCallback? onDone;
  const SwipeButton({super.key, required this.text, required this.kind, required this.onDone, this.step});

  @override
  State<SwipeButton> createState() => _SwipeButtonState();
}

class _SwipeButtonState extends State<SwipeButton> with TickerProviderStateMixin {
  static const _h = 68.0;
  static const _shade = [Shadow(color: Color(0x73000000), blurRadius: 8)];
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  /// Көріністің уақыты, секунд
  late final _tick = createTicker(_frame);
  final _time = ValueNotifier<double>(0);
  double _from = 0, _last = 0, _speed = 0;

  bool get _on => widget.onDone != null && widget.step == null;

  void _frame(Duration d) {
    final t = _from + d.inMicroseconds / 1e6, dt = t - _time.value;
    if (dt <= 0) return;
    final v = ((_c.value - _last).abs() / dt * .6).clamp(0.0, 1.0);
    _last = _c.value;
    _speed += (v - _speed) * (1 - math.exp(-dt * 9));
    _time.value = t;
  }

  void _run() {
    final go = widget.onDone != null && !MediaQuery.disableAnimationsOf(context);
    if (go && !_tick.isActive) {
      _from = _time.value;
      _tick.start();
    }
    if (!go && _tick.isActive) _tick.stop();
  }

  @override
  void initState() {
    super.initState();
    ByeArt.load().then((_) {
      if (mounted) setState(() {});
    });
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
    _tick.dispose();
    _time.dispose();
    _c.dispose();
    super.dispose();
  }

  /// Жазу үстінен солдан оңға баяу өтетін жарық, iPhone-ның бұрынғы «slide to unlock» жазуындай
  Widget _shine(Widget child) => AnimatedBuilder(
        animation: _time,
        child: child,
        builder: (_, child) {
          if (!_tick.isActive) return child!;
          final x = -1.8 + 3.6 * Curves.easeInOut.transform((_time.value % 5.2 / 3.6).clamp(0, 1));
          return ShaderMask(
            blendMode: BlendMode.modulate,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(x - .7, -.25),
              end: Alignment(x + .7, .25),
              colors: const [Color(0xCCFFFFFF), Colors.white, Color(0xCCFFFFFF)],
            ).createShader(r),
            child: child,
          );
        },
      );

  void _back() => _c.animateTo(0, curve: Curves.easeInOutCubic);

  void _end() {
    if (_c.value < .75) return _back();
    _c.animateTo(1, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    HapticFeedback.mediumImpact();
    widget.onDone?.call();
    // onDone қадам бастамаса (қате бірден шықса), тұтқа тұрып қалмасын
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted && widget.step == null) _back();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: _on,
      label: widget.text,
      onTap: _on ? widget.onDone : null,
      excludeSemantics: true,
      child: LayoutBuilder(builder: (_, box) {
        final road = widget.kind == Bye.road;
        // Скутер үйдің алдына дейін ғана барады, саусақтан қалмасын
        final way = box.maxWidth - _h - (road ? 58 : 0);
        return GestureDetector(
          onHorizontalDragStart: _on ? (_) => _c.stop() : null,
          onHorizontalDragUpdate: _on ? (d) => _c.value += d.delta.dx / way : null,
          onHorizontalDragEnd: _on ? (_) => _end() : null,
          onHorizontalDragCancel: _on ? _back : null,
          child: Opacity(
            opacity: widget.onDone == null ? .5 : 1,
            child: SizedBox(
              height: _h,
              child: Stack(children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: ByePainter(kind: widget.kind, k: () => _c.value, t: () => _time.value, v: () => _speed, repaint: Listenable.merge([_c, _time])),
                    ),
                  ),
                ),
                Positioned.fill(
                  left: widget.step == null ? _h : 16,
                  right: widget.step == null ? (road ? 84 : _h - 20) : (road ? 132 : _h + 4),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      child: widget.step != null
                          ? FittedBox(key: const ValueKey(1), fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                              const SizedBox(width: 12),
                              Text(widget.step!, style: const TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w600, color: Colors.white, shadows: _shade)),
                            ]))
                          : AnimatedBuilder(
                              key: const ValueKey(0),
                              animation: _c,
                              builder: (_, child) => Opacity(opacity: (1 - _c.value * 2.2).clamp(0, 1), child: child),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _shine(Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Text(widget.text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white, shadows: _shade)),
                                )),
                              ),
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
/// grab: false болса тұтқаны терезенің өзі салады (фоны жоғарғы шетіне дейін баратын терезе)
Future<T?> showSheet<T>(BuildContext context, WidgetBuilder builder, {bool grab = true}) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      clipBehavior: grab ? null : Clip.antiAlias,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [if (grab) const Grab(), Flexible(child: builder(ctx))]),
    );

/// Терезенің үстіндегі тұтқа
class Grab extends StatelessWidget {
  const Grab({super.key});
  @override
  Widget build(BuildContext context) => Container(width: 40, height: 5, margin: const EdgeInsets.fromLTRB(0, 10, 0, 12), decoration: BoxDecoration(color: kFaint, borderRadius: BorderRadius.circular(5)));
}

/// Сұрақ терезесі: жоғарғысы негізгі батырма, астындағысы бас тарту
Future<bool> askSheet(BuildContext context, {required String title, String text = '', required String ok, String? no, bool danger = false}) async =>
    await showSheet<bool>(
      context,
      (ctx) => SheetBox(title: title, children: [
        if (text.isNotEmpty) ...[Text(text, style: TextStyle(fontSize: 15, height: 1.4, color: kText2)), const SizedBox(height: 18)],
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52), backgroundColor: danger ? kDanger : null),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 6),
        TextButton(style: TextButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: kText2), onPressed: () => Navigator.pop(ctx, false), child: Text(no ?? tw('Болдырмау', 'Отмена', 'Cancel', 'Bekor qilish', 'Жокко чыгаруу'))),
      ]),
    ) ??
    false;
