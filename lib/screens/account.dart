import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../look.dart';
import '../api.dart';
import '../notify.dart';
import '../push.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/live/card.dart';
import '../widgets/menu_pop.dart';
import '../widgets/web/page.dart';
import 'avatar.dart';
import 'couriers.dart';
import 'home.dart';
import 'login.dart';
import 'orders.dart';
import 'work.dart';

/// «Аккаунт»: төменгі мәзірдің соңғы батырмасы. Түрі веб админдікімен бірдей (berik_adm: .acc_menu, berik_mobile.css, user 2026-12-23):
/// фон мен аватар, «Жеке деректер», плиткалар, тіл, тема, қалған бөлімдер тізімі. Барлық рөлде бір құрылыс
class AccountScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  final LiveCtl live;

  /// Төменгі мәзірде тұрмаған бөлімдер
  final List<Entry> more;

  /// Директордың вебтегі бөлімдері: Тағамдар плиткалары және тізім
  final List<WebItem> dish, set;
  final ValueChanged<WebItem> onWeb;

  /// Раздача бөлімі ашық адам ба (Бас тарту, Курьерлер тек соларға)
  final bool dist;

  /// Келу-кету белгілейтін адам ба (Директор белгілемейді)
  final bool att;

  /// Бастау бетіне өту
  final VoidCallback onStart;
  final Future<void> Function() onLang;
  const AccountScreen({super.key, required this.me, required this.live, required this.more, required this.dish, required this.set, required this.onWeb, required this.dist, required this.att, required this.onStart, required this.onLang});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _sc = ScrollController();

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.me['user'] as Map<String, dynamic>;
    final wa = '${widget.me['whatsapp'] ?? ''}', boss = widget.dish.isNotEmpty;
    final ava = u['ava'] is Map ? Map<String, dynamic>.from(u['ava'] as Map) : <String, dynamic>{'kind': '${u['img'] ?? ''}'.isEmpty ? 'none' : 'photo', 'img': '${u['img'] ?? ''}', 'bg': ''};
    final own = <(IconData, String, int, VoidCallback)>[
      for (final m in widget.more) (m.$1.icon, m.$1.label, m.$1.badge, () => _open(m.$2())),
      if (widget.dist) ...[
        (Fal.ban, tw('Бас тарту', 'Отказы', 'Refused', 'Rad etilgan', 'Баш тартуу'), 0,
            () => _open(Scaffold(appBar: AppBar(title: Text(tw('Бас тарту', 'Отказы', 'Refused', 'Rad etilgan', 'Баш тартуу'))), body: const OrdersList(sort: 'none')))),
        (Fal.motorcycle, tw('Курьерлер', 'Курьеры', 'Couriers', 'Kuryerlar', 'Курьерлер'), 0, () => _open(const CouriersScreen())),
      ],
    ];
    final pad = MediaQuery.paddingOf(context);
    final list = ListView(controller: _sc, padding: EdgeInsets.only(bottom: 20 + pad.bottom), children: [
      _head(u, ava),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _personal(u, ava),
          if (widget.att) Padding(padding: const EdgeInsets.only(top: 12), child: WorkBlock(onMore: () => _open(const WorkScreen(days: true)), onStart: widget.onStart)),
          if (boss)
            _tiles(Fal.utensils, tw('Тағамдар', 'Блюда', 'Dishes', 'Taomlar', 'Тамактар'), [for (final x in widget.dish) (x.icon, x.title, x.badge, () => widget.onWeb(x))])
          else if (own.isNotEmpty)
            _tiles(Fal.layerGroup, tw('Бөлімдер', 'Разделы', 'Sections', 'Bo‘limlar', 'Бөлүмдөр'), own),
          _line(),
          _h(Fal.globe, tw('Тіл', 'Язык', 'Language', 'Til', 'Тил')),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: LangRow(widget.onLang)),
          _line(),
          _h(Fal.adjust, tw('Тема', 'Тема', 'Theme', 'Mavzu', 'Тема')),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _looks()),
          if (boss || wa.isNotEmpty) ...[
            _line(),
            if (boss)
              for (final (i, s, n, f) in own) _row(i, s, f, badge: n),
            if (boss && own.isNotEmpty && widget.set.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Container(height: 1, color: kLine)),
            for (final x in widget.set) _row(x.icon, x.title, () => widget.onWeb(x), badge: x.badge),
            if (wa.isNotEmpty) _row(Fal.commentAltLines, tw('Көмек (WhatsApp)', 'Помощь (WhatsApp)', 'Help (WhatsApp)', 'Yordam (WhatsApp)', 'Жардам (WhatsApp)'), () => openUrl('https://wa.me/$wa')),
          ],
          const SizedBox(height: 26),
          Text('© BERIK POS, ${DateTime.now().year}', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: kMuted)),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: tw('#gprog-та ', 'Сделано в #gprog ', 'Made at #gprog ', '#gprog’da ', '#gprog’до ')),
              const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Ico(Far.heart, size: 13, color: Color(0xFFE5484D))),
              TextSpan(text: tw(' жасалған', '', '', ' yaratilgan', ' жасалган')),
            ]),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: kMuted),
          ),
        ]),
      ),
    ]);
    // Фон экранның жоғарғы шетінен басталады (вебтегідей). Төмен сырғытқанда сағат астына беттің өз түсі баяу шығады
    return Scaffold(
      backgroundColor: kCard,
      body: AnimatedBuilder(
        animation: _sc,
        child: list,
        builder: (_, w) {
          final k = !_sc.hasClients ? 0.0 : ((_sc.offset - 90) / 60).clamp(0.0, 1.0);
          final light = Look.i.dark || k < .5 && _night.contains(ava['bg']);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
            child: Stack(children: [
              w!,
              if (k > 0) Positioned(left: 0, right: 0, top: 0, height: pad.top, child: IgnorePointer(child: ColoredBox(color: kCard.withValues(alpha: k * .94)))),
            ]),
          );
        },
      ),
    );
  }

  /// Аспаны қараңғы фондар: сағат пен батарея ақ болады
  static const _night = {'city', 'yurt', 'cmoon', 'snow', 'space', 'earth', 'lamp'};

  /// Экранның шетінен шетіне фон, астында аватар, аты, лауазымы, нөмірі, бұрышында шығу батырмасы
  Widget _head(Map<String, dynamic> u, Map<String, dynamic> ava) {
    final top = MediaQuery.paddingOf(context).top, bg = '${ava['bg']}'.isNotEmpty, name = '${u['name']}'.trim();
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, height: 1.27, fontWeight: FontWeight.w600)),
      if ('${u['position']}'.isNotEmpty) Text('${u['position']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w600, color: kGreenH)),
      Text(phoneFmt('${u['phone']}'), maxLines: 1, style: TextStyle(fontSize: 13, height: 1.4, color: kMuted)),
    ]);
    return Stack(children: [
      GestureDetector(
        onTap: widget.live.poke,
        child: LiveCard(ava: ava, name: name, height: top + (bg ? 222 : 84), ctl: widget.live, size: 60, bottom: 4, right: bg ? 16 : 68, child: text),
      ),
      Positioned(
        top: top + (bg ? 14 : 30),
        right: 16,
        child: Semantics(
          button: true,
          label: tw('Шығу', 'Выйти', 'Log out', 'Chiqish', 'Чыгуу'),
          child: Material(
            color: bg ? const Color(0x59000000) : kPill,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => logout(context, widget.att),
              child: SizedBox(width: 40, height: 40, child: Center(child: Ico(Far.signOut, size: 17, color: bg ? Colors.white : kRed))),
            ),
          ),
        ),
      ),
    ]);
  }

  /// «Жеке деректер»: аты, аватар, фон, пароль бір терезеде
  Widget _personal(Map<String, dynamic> u, Map<String, dynamic> ava) => Material(
        color: kPill,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            widget.live.sleep(true);
            final r = await showSheet<Object?>(context, (_) => AvatarSheet(ava: ava, user: u), grab: false);
            // Терезе жабылып болған соң ғана оянады
            unawaited(Future<void>.delayed(const Duration(milliseconds: 400), () => mounted ? widget.live.sleep(false) : null));
            if (!mounted || r is! Map) return;
            setState(() => u.addAll(Map<String, dynamic>.from(r)));
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(children: [
              Ico(Fal.userEdit, size: 18, color: kGreenH, bold: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tw('Жеке деректер', 'Личные данные', 'Personal details', 'Shaxsiy ma’lumotlar', 'Жеке маалымат'), style: const TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w600)),
                  Text(tw('Аты, аватар, фон, пароль', 'Имя, аватар, фон, пароль', 'Name, avatar, cover, password', 'Ism, avatar, fon, parol', 'Аты, аватар, фон, сырсөз'), style: TextStyle(fontSize: 13, height: 1.3, color: kText2)),
                ]),
              ),
              Ico(Far.chevronRight, size: 13, color: kMuted),
            ]),
          ),
        ),
      );

  Widget _h(IconData i, String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [Ico(i, size: 15, color: kMuted, bold: true), const SizedBox(width: 6), Text(s, style: TextStyle(fontSize: 13, color: kMuted))]),
      );

  Widget _line() => Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: kLine);

  /// Үш бағанды плиткалар (вебтегі .bm_tile)
  Widget _tiles(IconData i, String title, List<(IconData, String, int, VoidCallback)> l) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _h(i, title),
          for (var a = 0; a < l.length; a += 3) ...[
            if (a > 0) const SizedBox(height: 8),
            Row(children: [
              for (var j = a; j < a + 3; j++) ...[if (j > a) const SizedBox(width: 8), Expanded(child: j < l.length ? _Tile(l[j]) : const SizedBox())],
            ]),
          ],
        ]),
      );

  Widget _looks() => Row(children: [
        for (final (i, (k, ic, s)) in [
          ('light', Fal.sun, tw('Жарық', 'Светлая', 'Light', 'Yorug‘', 'Жарык')),
          ('dark', Fal.moon, tw('Қараңғы', 'Тёмная', 'Dark', 'Qorong‘i', 'Караңгы')),
          ('auto', Fal.desktop, tw('Авто', 'Авто', 'Auto', 'Avto', 'Авто')),
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: Choice(s, Look.i.mode == k, () => setState(() => Look.i.set(k)), icon: ic)),
        ],
      ]);

  void _open(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Widget _row(IconData i, String s, VoidCallback onTap, {int badge = 0}) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            height: 54,
            child: Row(children: [
              SizedBox(width: 52, child: Center(child: Ico(i, size: 19, bold: true))),
              const SizedBox(width: 7),
              Expanded(child: Text(s, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))),
              if (badge > 0) Padding(padding: const EdgeInsets.only(right: 8), child: Cnt(badge)),
            ]),
          ),
        ),
      );
}

class _Tile extends StatefulWidget {
  final (IconData, String, int, VoidCallback) x;
  const _Tile(this.x);
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final (i, s, n, f) = widget.x;
    return AnimatedScale(
      scale: _down ? .96 : 1,
      duration: const Duration(milliseconds: 150),
      child: Material(
        color: kPill,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onHighlightChanged: (v) => setState(() => _down = v),
          onTap: f,
          child: SizedBox(
            height: 78,
            child: Stack(fit: StackFit.expand, children: [
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Ico(i, size: 22, color: kGreenH, bold: true),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(s, maxLines: 1, style: const TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w600))),
                ),
              ]),
              if (n > 0) Positioned(top: 6, right: 6, child: Cnt(n)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Аккаунттан шығу. Смена ашық кезде жібермейді
Future<void> logout(BuildContext context, bool att) async {
  void no(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  if (att && Shift.i.on) return no(errText(ApiError('on_shift')));
    final sure = await askSheet(context, title: tw('Аккаунттан шығасыз ба?', 'Выйти из аккаунта?', 'Log out of your account?', 'Akkauntdan chiqasizmi?', 'Аккаунттан чыгасызбы?'), ok: tw('Шығу', 'Выйти', 'Log out', 'Chiqish', 'Чыгуу'), danger: true);
    if (!sure) return;
    // Смена ашық па, серверден қайта сұраймыз: бастық админнен жауып қойған болуы мүмкін
    try {
      if (att) {
        final d = await Api.i.get('att');
        Api.i.onShift.value = d['shift'] != null;
        if (d['shift'] != null) throw ApiError('on_shift');
      }
    } on ApiError catch (e) {
      if (!context.mounted) return;
      if (e.code == 'on_shift' || e.code == 'network') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
        return;
      }
    }
    await Push.i.stop();
    Notifier.i.stop();
    Shift.i.stop();
    await Api.i.logout();
    unawaited(WebPage.forget());
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

/// Тіл таңдау, вебтегідей 5 тіл
class LangRow extends StatelessWidget {
  final Future<void> Function() onLang;
  const LangRow(this.onLang, {super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, l) in langs.indexed) ...[if (i > 0) const SizedBox(width: 6), _i(l.$1, l.$2)],
      ]);

  Widget _i(String k, String s) => Expanded(
        child: Choice(s, Api.i.lang == k, () async {
          await Api.i.setLang(k);
          await onLang();
        }),
      );
}

/// Бірнеше таңдаудың бірі (вебтегі .acc_lang_i): таңдалғаны ашық жасыл
class Choice extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  const Choice(this.text, this.on, this.onTap, {super.key, this.icon});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? kGreenBg : kPill,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: on ? null : onTap,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (icon != null) ...[Ico(icon!, size: 16, color: on ? kGreenT : kInk, bold: true), const SizedBox(width: 6)],
                    Text(text, style: TextStyle(fontSize: icon == null ? 12 : 13, fontWeight: FontWeight.w600, color: on ? kGreenT : kInk)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}
