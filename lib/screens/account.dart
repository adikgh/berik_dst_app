import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../look.dart';
import '../api.dart';
import '../notify.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/live/card.dart';
import 'avatar.dart';
import 'couriers.dart';
import 'home.dart';
import 'login.dart';
import 'orders.dart';
import 'work.dart';

/// «Аккаунт»: төменгі мәзірдің соңғы батырмасы (user 2026-12-23, бұрынғы «Тағы» терезесі осыған қосылды).
/// Аты, ашық «Жұмыс» блогы, мәзірге сыймаған бөлімдер, құпиясөз, тіл, шығу
class AccountScreen extends StatefulWidget {
  final Map<String, dynamic> me;

  /// Төменгі мәзірге сыймаған бөлімдер
  final List<Entry> more;

  /// Раздача бөлімі ашық адам ба (Бас тарту, Курьерлер тек соларға)
  final bool dist;

  /// Келу-кету белгілейтін адам ба (Директор белгілемейді)
  final bool att;

  /// Бастау бетіне өту
  final VoidCallback onStart;
  final Future<void> Function() onLang;
  const AccountScreen({super.key, required this.me, required this.more, required this.dist, required this.att, required this.onStart, required this.onLang});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _live = LiveCtl();
  final _sc = ScrollController();
  static const _looks = ['auto', 'light', 'dark'];

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  Future<void> _password() async {
    final ok = await showSheet<bool>(context, (_) => const _PasswordSheet());
    if (ok == true && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tw('Құпиясөз ауысты', 'Пароль изменён', 'Password changed', 'Parol o‘zgartirildi', 'Сырсөз алмашты'))));
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.me['user'] as Map<String, dynamic>;
    final cmp = '${(widget.me['company'] as Map)['name']}';
    final wa = '${widget.me['whatsapp'] ?? ''}';
    final name = '${u['name']}'.trim();
    final own = [
      for (final m in widget.more) _row(m.$1.icon, m.$1.label, () => _open(m.$2()), badge: m.$1.badge),
      if (widget.dist) ...[
        _row(Fal.ban, tw('Бас тарту', 'Отказы', 'Refused', 'Rad etilgan', 'Баш тартуу'),
            () => _open(Scaffold(appBar: AppBar(title: Text(tw('Бас тарту', 'Отказы', 'Refused', 'Rad etilgan', 'Баш тартуу'))), body: const OrdersList(sort: 'none')))),
        _row(Fal.motorcycle, tw('Курьерлер', 'Курьеры', 'Couriers', 'Kuryerlar', 'Курьерлер'), () => _open(const CouriersScreen())),
      ],
    ];
    final full = u['ava'] is Map, pad = MediaQuery.paddingOf(context);
    final list = ListView(controller: _sc, padding: EdgeInsets.only(bottom: 24 + pad.bottom), children: [
      if (full) _me(u, name, cmp),
      Padding(padding: EdgeInsets.fromLTRB(16, full ? 0 : 12, 16, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!full) _box(_old(u, name, cmp)),
        if (widget.att) Padding(padding: const EdgeInsets.only(bottom: 14), child: WorkBlock(onMore: () => _open(const WorkScreen(days: true)), onStart: widget.onStart)),
        if (own.isNotEmpty) _list(own),
        _list([
          _row(Far.key, tw('Құпиясөзді өзгерту', 'Сменить пароль', 'Change password', 'Parolni o‘zgartirish', 'Сырсөздү өзгөртүү'), _password),
          if (wa.isNotEmpty) _row(Far.commentAltLines, tw('Көмек (WhatsApp)', 'Помощь (WhatsApp)', 'Help (WhatsApp)', 'Yordam (WhatsApp)', 'Жардам (WhatsApp)'), () => openUrl('https://wa.me/$wa')),
        ]),
        _box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _h(Far.globe, tw('Тіл', 'Язык', 'Language', 'Til', 'Тил')),
          const SizedBox(height: 12),
          LangRow(widget.onLang),
        ])),
        _box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _h(Look.i.dark ? Far.moon : Far.sun, tw('Тақырып', 'Тема', 'Theme', 'Mavzu', 'Тема')),
          const SizedBox(height: 12),
          SubMenu(
            [(tw('Авто', 'Авто', 'Auto', 'Avto', 'Авто'), 0), (tw('Ақ', 'Светлая', 'Light', 'Yorug‘', 'Ак'), 0), (tw('Қараңғы', 'Тёмная', 'Dark', 'Qorong‘i', 'Караңгы'), 0)],
            _looks.indexOf(Look.i.mode),
            (i) => setState(() => Look.i.set(_looks[i])),
            gray: true,
          ),
        ])),
        Material(
          color: kRedBg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => logout(context, widget.att),
            child: SizedBox(
              height: 52,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Ico(Far.signOut, size: 17, color: kRed),
                const SizedBox(width: 10),
                Text(tw('Шығу', 'Выйти', 'Log out', 'Chiqish', 'Чыгуу'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: kRed)),
              ]),
            ),
          ),
        ),
      ])),
    ]);
    if (!full) return Scaffold(appBar: AppBar(title: Text(tw('Аккаунт', 'Аккаунт', 'Account', 'Akkaunt', 'Аккаунт'))), body: list);
    // Фон экранның жоғарғы шетінен басталады (вебтегідей). Төмен сырғытқанда сағат астына беттің өз түсі баяу шығады
    return Scaffold(
      body: AnimatedBuilder(
        animation: _sc,
        child: list,
        builder: (_, w) {
          final k = !_sc.hasClients ? 0.0 : ((_sc.offset - 90) / 60).clamp(0.0, 1.0);
          final light = Look.i.dark || k < .5 && _night.contains((u['ava'] as Map)['bg']);
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
            child: Stack(children: [
              w!,
              if (k > 0) Positioned(left: 0, right: 0, top: 0, height: pad.top, child: IgnorePointer(child: ColoredBox(color: kBg.withValues(alpha: k * .94)))),
            ]),
          );
        },
      ),
    );
  }

  /// Аспаны қараңғы фондар: сағат пен батарея ақ болады
  static const _night = {'city', 'yurt', 'cmoon', 'snow', 'space', 'earth', 'lamp'};

  /// Сервер аватар мен фонды әлі білмесе, бұрынғы түрі
  Widget _old(Map<String, dynamic> u, String name, String cmp) => Row(children: [
        Avatar(name, img: '${u['img'] ?? ''}', size: 64),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            Text(phoneFmt('${u['phone']}'), style: TextStyle(fontSize: 15, color: kMuted)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [Tag('${u['position']}', kGreen), Tag(cmp, kText2)]),
          ]),
        ),
      ]);

  /// Тірі аватар, артында экранның шетінен шетіне қозғалатын фон, астында жазуы бар батырма (user 2026-12-23: вебтегідей)
  Widget _me(Map<String, dynamic> u, String name, String cmp) {
    final ava = Map<String, dynamic>.from(u['ava'] as Map);
    final head = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w600)),
      const SizedBox(height: 2),
      Text([u['position'], cmp].where((s) => '$s'.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: kGreenT)),
      Text(phoneFmt('${u['phone']}'), style: TextStyle(fontSize: 14, color: kText2)),
    ]);
    Future<void> edit() async {
      _live.sleep(true);
      final r = await showSheet<Object?>(context, (_) => AvatarSheet(ava: ava, name: name, head: head), grab: false);
      // Терезе жабылып болған соң ғана оянады
      unawaited(Future<void>.delayed(const Duration(milliseconds: 400), () => mounted ? _live.sleep(false) : null));
      if (!mounted) return;
      if (r is! Map) return;
      setState(() {
        u['ava'] = r;
        u['img'] = r['img'];
      });
    }

    final top = MediaQuery.paddingOf(context).top;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GestureDetector(onTap: _live.poke, child: LiveCard(ava: ava, name: name, height: top + ('${ava['bg']}'.isEmpty ? 132 : 210), ctl: _live, child: head)),
      Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: _list([_row(Far.smile, tw('Аватар мен фон', 'Аватар и фон', 'Avatar and cover', 'Avatar va fon', 'Аватар жана фон'), edit)])),
    ]);
  }

  Widget _box(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Card(child: Padding(padding: const EdgeInsets.all(16), child: w)));

  Widget _h(IconData i, String s) => Row(children: [Ico(i, size: 15, color: kMuted), const SizedBox(width: 8), Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))]);

  void _open(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Widget _list(List<Widget> rows) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Card(
          child: Column(children: [
            for (final (i, r) in rows.indexed) ...[if (i > 0) Divider(height: 1, indent: 66, color: kLine), r],
          ]),
        ),
      );

  Widget _row(IconData i, String s, VoidCallback onTap, {int badge = 0}) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(11)), child: Center(child: Ico(i, size: 17))),
            const SizedBox(width: 12),
            Expanded(child: Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            if (badge > 0) ...[
              Container(
                height: 22,
                constraints: const BoxConstraints(minWidth: 22),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(color: const Color(0xFFE74C3C), borderRadius: BorderRadius.circular(11)),
                child: Center(widthFactor: 1, child: Text('$badge', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white))),
              ),
              const SizedBox(width: 10),
            ],
            Ico(Far.chevronRight, size: 13, color: kFaint),
          ]),
        ),
      );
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
    Notifier.i.stop();
    Shift.i.stop();
    await Api.i.logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet();

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  static const _min = 4;
  final _c = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final p = _c.text.trim();
    if (p.length < _min) return setState(() => _err = tw('Кемінде $_min таңба керек', 'Нужно не менее $_min символов', 'At least $_min characters', 'Kamida $_min ta belgi kerak', 'Кеминде $_min белги керек'));
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Api.i.changePassword(p);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = errText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SheetBox(title: tw('Құпиясөзді өзгерту', 'Сменить пароль', 'Change password', 'Parolni o‘zgartirish', 'Сырсөздү өзгөртүү'), children: [
        TextField(
          controller: _c,
          autofocus: true,
          obscureText: _hide,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onChanged: (_) => _err == null ? null : setState(() => _err = null),
          onSubmitted: (_) => _busy ? null : _save(),
          style: const TextStyle(fontSize: 17),
          decoration: InputDecoration(
            hintText: tw('Жаңа құпиясөз', 'Новый пароль', 'New password', 'Yangi parol', 'Жаңы сырсөз'),
            errorText: _err,
            helperText: tw('Келесі жолы осымен кіресіз', 'В следующий раз входите с ним', 'Use it the next time you log in', 'Keyingi safar shu bilan kirasiz', 'Кийинки жолу ушуну менен киресиз'),
            suffixIcon: IconButton(
              tooltip: _hide ? tw('Көрсету', 'Показать', 'Show', 'Ko‘rsatish', 'Көрсөтүү') : tw('Жасыру', 'Скрыть', 'Hide', 'Yashirish', 'Жашыруу'),
              icon: Ico(_hide ? Far.eye : Far.eyeSlash),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(tw('Сақтау', 'Сохранить', 'Save', 'Saqlash', 'Сактоо'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ]);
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
