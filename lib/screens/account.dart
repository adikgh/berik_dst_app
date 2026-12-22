import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../notify.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'couriers.dart';
import 'login.dart';
import 'more.dart';

/// Аккаунт беті, вебтегідей (orders/dist/acc.php): профиль, тіл, жұмысшылар, құпиясөз, көмек, шығу
class AccountScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  final bool dist;
  final bool att;
  final Future<void> Function() onLang;
  const AccountScreen({super.key, required this.me, required this.dist, required this.att, required this.onLang});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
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
    return Scaffold(
      appBar: AppBar(title: Text(tw('Аккаунт', 'Аккаунт', 'Account', 'Akkaunt', 'Аккаунт'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom), children: [
        _box(Row(children: [
          Avatar(name, img: '${u['img'] ?? ''}', size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              Text(phoneFmt('${u['phone']}'), style: const TextStyle(fontSize: 15, color: kMuted)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [Tag('${u['position']}', kGreen), Tag(cmp, kText2)]),
            ]),
          ),
        ])),
        _box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _h(Far.globe, tw('Тіл', 'Язык', 'Language', 'Til', 'Тил')),
          const SizedBox(height: 12),
          LangRow(() async {
            await widget.onLang();
            if (mounted) setState(() {});
          }),
        ])),
        Card(
          child: Column(children: [
            if (widget.dist) ...[
              _row(Far.motorcycle, tw('Курьерлер', 'Курьеры', 'Couriers', 'Kuryerlar', 'Курьерлер'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CouriersScreen()))),
              const Divider(height: 1, color: kLine),
            ],
            _row(Far.key, tw('Құпиясөзді өзгерту', 'Сменить пароль', 'Change password', 'Parolni o‘zgartirish', 'Сырсөздү өзгөртүү'), _password),
            if (wa.isNotEmpty) ...[const Divider(height: 1, color: kLine), _row(Far.commentAltLines, tw('Көмек (WhatsApp)', 'Помощь (WhatsApp)', 'Help (WhatsApp)', 'Yordam (WhatsApp)', 'Жардам (WhatsApp)'), () => openUrl('https://wa.me/$wa'))],
          ]),
        ),
        const SizedBox(height: 14),
        Material(
          color: kRedBg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => logout(context, widget.att),
            child: SizedBox(
              height: 52,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Ico(Far.signOut, size: 17, color: kRed),
                const SizedBox(width: 10),
                Text(tw('Шығу', 'Выйти', 'Log out', 'Chiqish', 'Чыгуу'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: kRed)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _box(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Card(child: Padding(padding: const EdgeInsets.all(16), child: w)));

  Widget _h(IconData i, String s) => Row(children: [Ico(i, size: 15, color: kMuted), const SizedBox(width: 8), Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))]);

  Widget _row(IconData i, String s, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(11)), child: Center(child: Ico(i, size: 17))),
            const SizedBox(width: 12),
            Expanded(child: Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            const Ico(Far.chevronRight, size: 13, color: Color(0xFFC3C6CC)),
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
