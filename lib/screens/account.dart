import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import 'couriers.dart';
import 'login.dart';
import 'orders.dart';

class AccountScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  final Future<void> Function() onLang;

  /// Раздача бөлімі ашық адам ма (Бас тарту, Курьерлер тек соларға)
  final bool dist;

  /// Төменгі мәзірге сыймаған бөлімдер
  final List<(BarItem, Widget Function())> more;

  /// Келу-кету белгілейтін адам ба (Директор белгілемейді)
  final bool att;
  const AccountScreen({super.key, required this.me, required this.onLang, required this.dist, this.more = const [], this.att = true});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Future<void> _password() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tw('Құпиясөзді өзгерту', 'Сменить пароль')),
        scrollable: true,
        content: TextField(controller: c, autofocus: true, autocorrect: false, enableSuggestions: false, decoration: InputDecoration(hintText: tw('Жаңа құпиясөз', 'Новый пароль'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tw('Болдырмау', 'Отмена'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tw('Сақтау', 'Сохранить'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.i.changePassword(c.text.trim());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tw('Сақталды', 'Сохранено'))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
  }

  Future<void> _logout() async {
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
    await Api.i.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.me['user'] as Map<String, dynamic>;
    final cmp = widget.me['company'] as Map<String, dynamic>;
    final wa = '${widget.me['whatsapp'] ?? ''}';
    final img = Api.i.img('${u['img'] ?? ''}');
    final name = '${u['name']}'.trim();
    return Scaffold(
      appBar: AppBar(title: Text(tw('Тағы', 'Ещё'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(padding: listPad(context), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: kGreen.withValues(alpha: .15),
                backgroundImage: img.isEmpty ? null : NetworkImage(img),
                child: img.isEmpty
                    ? Text(name.isEmpty ? '?' : name[0].toUpperCase(),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: kGreen))
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(phoneFmt('${u['phone']}'), style: const TextStyle(color: Colors.black54)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, children: [
                    if ('${u['position']}'.isNotEmpty) Chip(label: Text('${u['position']}'), visualDensity: VisualDensity.compact),
                    if ('${cmp['name']}'.isNotEmpty) Chip(label: Text('${cmp['name']}'), visualDensity: VisualDensity.compact),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
        if (widget.more.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              for (final m in widget.more)
                ListTile(
                  leading: Icon(m.$1.icon, color: kGreen),
                  title: Text(m.$1.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (m.$1.badge > 0) Badge(label: Text('${m.$1.badge}')),
                    const Icon(Icons.chevron_right),
                  ]),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => m.$2())),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Icon(Icons.language, color: Colors.black54),
              const SizedBox(width: 10),
              Text(tw('Тіл', 'Язык')),
              const Spacer(),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: 'kz', label: Text('ҚАЗ')), ButtonSegment(value: 'ru', label: Text('РУС'))],
                selected: {Api.i.lang == 'ru' ? 'ru' : 'kz'},
                onSelectionChanged: (s) async {
                  await Api.i.setLang(s.first);
                  await widget.onLang();
                },
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(children: [
            if (widget.dist) ...[
              ListTile(
                leading: const Icon(Icons.block),
                title: Text(tw('Бас тарту', 'Отказы')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: Text(tw('Бас тарту', 'Отказы'))),
                    body: const OrdersList(sort: 'none'),
                  ),
                )),
              ),
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text(tw('Курьерлер', 'Курьеры')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CouriersScreen())),
              ),
            ],
            ListTile(
              leading: const Icon(Icons.key_outlined),
              title: Text(tw('Құпиясөзді өзгерту', 'Сменить пароль')),
              trailing: const Icon(Icons.chevron_right),
              onTap: _password,
            ),
            if (wa.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.support_agent),
                title: Text(tw('Көмек (WhatsApp)', 'Помощь (WhatsApp)')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openUrl('https://wa.me/$wa'),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        Card(
          child: ValueListenableBuilder<bool>(
            valueListenable: Api.i.onShift,
            builder: (_, on, __) => ListTile(
              enabled: !on,
              leading: Icon(Icons.logout, color: on ? null : Colors.red),
              title: Text(tw('Шығу', 'Выйти'), style: TextStyle(color: on ? null : Colors.red)),
              subtitle: on ? Text(errText('on_shift')) : null,
              onTap: _logout,
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Center(child: Text('Berik POS', style: TextStyle(color: Colors.black38))),
      ]),
    );
  }
}
