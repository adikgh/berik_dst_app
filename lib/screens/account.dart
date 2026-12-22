import 'package:flutter/material.dart';

import '../api.dart';
import '../notify.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'couriers.dart';
import 'login.dart';
import 'orders.dart';
import 'work.dart';

class AccountScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  final Future<void> Function() onLang;

  /// Раздача бөлімі ашық адам ма (Бас тарту, Курьерлер тек соларға)
  final bool dist;

  /// Төменгі мәзірге сыймаған бөлімдер
  final List<(BarItem, Widget Function())> more;

  /// Келу-кету белгілейтін адам ба (Директор белгілемейді)
  final bool att;

  /// Тапсырма бөлімі (мәзірде тұрмаса)
  final (BarItem, Widget Function())? task;
  const AccountScreen({super.key, required this.me, required this.onLang, required this.dist, this.more = const [], this.att = true, this.task});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Future<void> _password() async {
    final ok = await showSheet<bool>(context, (_) => const _PasswordSheet());
    if (ok == true && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tw('Құпиясөз ауысты', 'Пароль изменён'))));
  }

  Future<void> _logout() async {
    final sure = await askSheet(context, title: tw('Аккаунттан шығасыз ба?', 'Выйти из аккаунта?'), ok: tw('Шығу', 'Выйти'), danger: true);
    if (!sure) return;
    // Смена ашық па, серверден қайта сұраймыз: бастық админнен жауып қойған болуы мүмкін
    try {
      if (widget.att) {
        final d = await Api.i.get('att');
        Api.i.onShift.value = d['shift'] != null;
        if (d['shift'] != null) throw ApiError('on_shift');
      }
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'on_shift' || e.code == 'network') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
        return;
      }
    }
    Notifier.i.stop();
    Shift.i.stop();
    await Api.i.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  void _open(Widget Function() w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w()));

  @override
  Widget build(BuildContext context) {
    final u = widget.me['user'] as Map<String, dynamic>;
    final cmp = widget.me['company'] as Map<String, dynamic>;
    final wa = '${widget.me['whatsapp'] ?? ''}';
    final name = '${u['name']}'.trim();
    final task = widget.task;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(tw('Тағы', 'Ещё'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: ListenableBuilder(
        listenable: Shift.i,
        builder: (_, __) => ListView(padding: listPad(context, all: 16), children: [
          Row(children: [
            Avatar(name, img: '${u['img'] ?? ''}', size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text(['${u['position']}', '${cmp['name']}'].where((x) => x.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF6B726D))),
                Text(phoneFmt('${u['phone']}'), style: const TextStyle(color: Color(0xFF6B726D))),
              ]),
            ),
          ]),
          if (Shift.i.on) ...[const SizedBox(height: 16), const ShiftCard(soft: true)],
          if (widget.att) ...[
            _title(Icons.badge_outlined, tw('Менің жұмысым', 'Моя работа')),
            _tiles([
              _Tile(Icons.timer_outlined, tw('Жұмыс', 'Работа'), () => openWork(context)),
              if (task != null) _Tile(task.$1.icon, task.$1.label, () => _open(task.$2), badge: task.$1.badge),
            ]),
          ],
          if (widget.more.isNotEmpty || widget.dist) ...[
            _title(Icons.receipt_long_outlined, tw('Тапсырыс', 'Заказы')),
            _tiles([
              for (final m in widget.more) _Tile(m.$1.icon, m.$1.label, () => _open(m.$2), badge: m.$1.badge),
              if (widget.dist) ...[
                _Tile(Icons.two_wheeler_outlined, tw('Курьерлер', 'Курьеры'), () => _open(() => const CouriersScreen())),
                _Tile(
                    Icons.block,
                    tw('Бас тарту', 'Отказы'),
                    () => _open(() => Scaffold(
                          appBar: AppBar(title: Text(tw('Бас тарту', 'Отказы'), style: const TextStyle(fontWeight: FontWeight.w800))),
                          body: const OrdersList(sort: 'none'),
                        ))),
              ],
            ]),
          ],
          _title(Icons.language, tw('Тіл', 'Язык')),
          Row(children: [_lang('kz', 'ҚАЗ'), const SizedBox(width: 8), _lang('ru', 'РУС')]),
          _title(Icons.person_outline, tw('Аккаунт', 'Аккаунт')),
          _tiles([
            _Tile(Icons.key_outlined, tw('Құпиясөз', 'Пароль'), _password),
            if (wa.isNotEmpty) _Tile(Icons.support_agent, tw('Көмек', 'Помощь'), () => openUrl('https://wa.me/$wa')),
            _Tile(Icons.logout, tw('Шығу', 'Выйти'), Shift.i.on ? null : _logout, red: true),
          ]),
          if (Shift.i.on)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(tw('Смена ашық кезде аккаунттан шығуға болмайды', 'Пока смена открыта, выйти из аккаунта нельзя'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Color(0xFF6B726D))),
            ),
        ]),
      ),
    );
  }

  Widget _title(IconData i, String s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Divider(height: 1, color: Color(0xFFE7E9E7))),
        Row(children: [Icon(i, size: 19, color: const Color(0xFF6B726D)), const SizedBox(width: 8), Text(s, style: const TextStyle(fontSize: 15, color: Color(0xFF6B726D)))]),
        const SizedBox(height: 12),
      ]);

  /// Онлайн админканың «Тағы» терезесіндегідей: қатарда 3 плитка
  Widget _tiles(List<_Tile> l) => LayoutBuilder(
        builder: (_, box) => Wrap(spacing: 8, runSpacing: 8, children: [for (final t in l) SizedBox(width: (box.maxWidth - 16) / 3, child: t)]),
      );

  Widget _lang(String k, String s) {
    final on = (Api.i.lang == 'ru' ? 'ru' : 'kz') == k;
    return Expanded(
      child: Semantics(
        selected: on,
        child: Material(
          color: on ? const Color(0xFFE3F4EC) : const Color(0xFFF1F1EF),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: on
                ? null
                : () async {
                    await Api.i.setLang(k);
                    await widget.onLang();
                  },
            child: SizedBox(height: 48, child: Center(child: Text(s, style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w800 : FontWeight.w500, color: on ? const Color(0xFF08794B) : kInk)))),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onTap;
  final int badge;
  final bool red;
  const _Tile(this.icon, this.text, this.onTap, {this.badge = 0, this.red = false});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        child: Opacity(
          opacity: onTap == null ? .45 : 1,
          child: Material(
            color: const Color(0xFFF1F1EF),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: SizedBox(
                height: 92,
                child: Stack(children: [
                  Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, size: 28, color: red ? kRed : const Color(0xFF08794B)),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: red ? kRed : kInk))),
                      ),
                    ]),
                  ),
                  if (badge > 0)
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 22),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(11)),
                        child: Text('$badge', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );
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
    if (p.length < _min) return setState(() => _err = tw('Кемінде $_min таңба керек', 'Нужно не менее $_min символов'));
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
  Widget build(BuildContext context) => SheetBox(title: tw('Құпиясөзді өзгерту', 'Сменить пароль'), children: [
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
            hintText: tw('Жаңа құпиясөз', 'Новый пароль'),
            errorText: _err,
            helperText: tw('Келесі жолы осымен кіресіз', 'В следующий раз входите с ним'),
            suffixIcon: IconButton(
              tooltip: _hide ? tw('Көрсету', 'Показать') : tw('Жасыру', 'Скрыть'),
              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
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
              : Text(tw('Сақтау', 'Сохранить'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ]);
}
