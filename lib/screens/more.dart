import 'package:flutter/material.dart';

import '../api.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'account.dart';
import 'couriers.dart';
import 'home.dart';
import 'orders.dart';

/// «Тағы» терезесі: вебтің «Ещё» парағының дәл өзі (berik_mobile.css .bm_*): бет үстіне астынан шығады, төменгі мәзір үстінде қалады
class MoreSheet extends StatelessWidget {
  final AnimationController ctl;
  final Map<String, dynamic> me;

  /// Төменгі мәзірге сыймаған бөлімдер
  final List<Entry> more;

  /// Раздача бөлімі ашық адам ба (Бас тарту, Курьерлер тек соларға)
  final bool dist;

  /// Келу-кету белгілейтін адам ба (Директор белгілемейді)
  final bool att;
  final Future<void> Function() onLang;
  const MoreSheet(this.ctl, {super.key, required this.me, required this.more, required this.dist, required this.att, required this.onLang});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final v = Curves.easeOutCubic.transform(ctl.value);
    return Stack(children: [
      Positioned.fill(
        child: Semantics(
          button: true,
          label: tw('Жабу', 'Закрыть', 'Close', 'Yopish', 'Жабуу'),
          child: GestureDetector(onTap: ctl.reverse, child: ColoredBox(color: const Color(0xFF111827).withValues(alpha: .42 * v))),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: FractionalTranslation(
          translation: Offset(0, 1 - v),
          child: GestureDetector(
            onVerticalDragUpdate: (d) => ctl.value -= d.delta.dy / (h * .6),
            onVerticalDragEnd: (d) => d.velocity.pixelsPerSecond.dy > 300 || ctl.value < .7 ? ctl.reverse() : ctl.forward(),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxHeight: h * .82, maxWidth: 560),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 40, offset: Offset(0, -10))],
              ),
              child: Material(type: MaterialType.transparency, child: ListenableBuilder(listenable: Shift.i, builder: (context, _) => _body(context))),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _body(BuildContext context) {
    final u = me['user'] as Map<String, dynamic>;
    final wa = '${me['whatsapp'] ?? ''}';
    final name = '${u['name']}'.trim();
    void open(Widget Function() w) {
      ctl.reverse();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => w()));
    }

    final tiles = [
      for (final m in more) _Tile(m.$1.icon, m.$1.label, () => open(m.$2), badge: m.$1.badge),
      if (dist) ...[
        _Tile(
            Fal.ban,
            tw('Бас тарту', 'Отказы', 'Refused', 'Rad etilgan', 'Баш тартуу'),
            () => open(() => Scaffold(appBar: AppBar(title: Text(tw('Бас тарту', 'Отказы', 'Refused', 'Rad etilgan', 'Баш тартуу'))), body: const OrdersList(sort: 'none')))),
        _Tile(Fal.motorcycle, tw('Курьерлер', 'Курьеры', 'Couriers', 'Kuryerlar', 'Курьерлер'), () => open(() => const CouriersScreen())),
      ],
      _Tile(Fal.user, tw('Аккаунт', 'Аккаунт', 'Account', 'Akkaunt', 'Аккаунт'), () => open(() => AccountScreen(me: me, dist: dist, att: att, onLang: onLang))),
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const Grab(),
      Flexible(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.paddingOf(context).bottom),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
              child: Row(children: [
                Avatar(name, img: '${u['img'] ?? ''}', size: 48, square: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    Text(phoneFmt('${u['phone']}'), style: const TextStyle(fontSize: 14, color: kMuted)),
                  ]),
                ),
                IconBtn(Far.signOut, tw('Шығу', 'Выйти', 'Log out', 'Chiqish', 'Чыгуу'), () {
                  ctl.reverse();
                  logout(context, att);
                }, size: 40, color: kRed),
              ]),
            ),
            const _Line(),
            LayoutBuilder(
              builder: (_, box) => Wrap(spacing: 8, runSpacing: 8, children: [for (final t in tiles) SizedBox(width: (box.maxWidth - 16) / 3, child: t)]),
            ),
            const _Line(),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Row(children: [const Ico(Fal.globe, size: 13, color: kMuted), const SizedBox(width: 6), Text(tw('Тіл', 'Язык', 'Language', 'Til', 'Тил'), style: const TextStyle(fontSize: 13, color: kMuted))]),
            ),
            LangRow(onLang),
            if (wa.isNotEmpty) ...[
              const _Line(),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => openUrl('https://wa.me/$wa'),
                child: SizedBox(
                  height: 54,
                  child: Row(children: [
                    const SizedBox(width: 8),
                    const Ico(Fal.headset, size: 18),
                    const SizedBox(width: 18),
                    Text(tw('Көмек (WhatsApp)', 'Помощь (WhatsApp)', 'Help (WhatsApp)', 'Yordam (WhatsApp)', 'Жардам (WhatsApp)'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }
}

class _Line extends StatelessWidget {
  const _Line();
  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1, color: kLine));
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final int badge;
  const _Tile(this.icon, this.text, this.onTap, {this.badge = 0});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: kPill,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: SizedBox(
              height: 78,
              child: Stack(children: [
                Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Ico(icon, size: 22, color: kGreenH),
                    const SizedBox(height: 9),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                    ),
                  ]),
                ),
                if (badge > 0)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      height: 20,
                      constraints: const BoxConstraints(minWidth: 20),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(color: const Color(0xFFE74C3C), borderRadius: BorderRadius.circular(10)),
                      child: Center(widthFactor: 1, child: Text('$badge', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white))),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
}

/// Тіл таңдау, вебтегідей 5 тіл
class LangRow extends StatelessWidget {
  final Future<void> Function() onLang;
  const LangRow(this.onLang, {super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, l) in langs.indexed) ...[if (i > 0) const SizedBox(width: 6), _i(l.$1, l.$2)],
      ]);

  Widget _i(String k, String s) {
    final on = Api.i.lang == k;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? kGreenBg : kPill,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: on
                ? null
                : () async {
                    await Api.i.setLang(k);
                    await onLang();
                  },
            child: SizedBox(height: 42, child: Center(child: Text(s, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? kGreenH : kInk)))),
          ),
        ),
      ),
    );
  }
}
