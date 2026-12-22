import 'package:flutter/material.dart';

import '../api.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'work.dart';
import 'order_detail.dart';

/// Тапсырыстар: бүгінгі бәрі, іздеу мен сүзгі. Тек қарау.
class AllOrdersScreen extends StatefulWidget {
  const AllOrdersScreen({super.key});

  @override
  State<AllOrdersScreen> createState() => _AllOrdersScreenState();
}

class _AllOrdersScreenState extends State<AllOrdersScreen> {
  List<Map<String, dynamic>>? _list;
  Object? _err;
  String _q = '';
  int _f = 0; // 0 ашық, 1 жабылған, 2 бәрі
  int _ver = -1;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_onPoll);
  }

  @override
  void dispose() {
    Notifier.i.removeListener(_onPoll);
    super.dispose();
  }

  void _onPoll() {
    if (_ver != Notifier.i.version) _load();
  }

  Future<void> _load() async {
    _ver = Notifier.i.version;
    try {
      final d = await Api.i.get('all');
      if (!mounted) return;
      setState(() {
        _list = List<Map<String, dynamic>>.from(d['orders'] as List);
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _list ?? const <Map<String, dynamic>>[];
    final open = all.where((o) => o['closed'] != true).length;
    final q = _q.trim().toLowerCase();
    final dq = q.replaceAll(RegExp(r'[\s()+-]'), '');
    // іздегенде сүзгіге қарамай бәрінен іздейді
    final l = all.where((o) => q.isEmpty
        ? _f == 2 || (o['closed'] == true) == (_f == 1)
        : '${o['number']}'.toLowerCase().contains(q) || (dq.isNotEmpty && '${o['phone']}'.contains(dq)) || '${o['address']}'.toLowerCase().contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tw('Тапсырыстар', 'Заказы'), style: const TextStyle(fontWeight: FontWeight.w800)), actions: const [ShiftChip()]),
      body: _list == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tw('Нөмірі, телефон не мекенжай', 'Номер, телефон или адрес'), isDense: true),
                ),
              ),
              if (q.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: SubMenu(
                    [(tw('Ашық', 'Открытые'), open), (tw('Жабық', 'Закрытые'), all.length - open), (tw('Бәрі', 'Все'), all.length)],
                    _f,
                    (i) => setState(() => _f = i),
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: l.isEmpty
                      ? EmptyBox(Icons.receipt_long_outlined, q.isEmpty ? tw('Тапсырыс жоқ', 'Заказов нет') : tw('Табылмады', 'Не найдено'))
                      : ListView.separated(
                          padding: listPad(context),
                          itemCount: l.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _row(l[i]),
                        ),
                ),
              ),
            ]),
    );
  }

  Widget _row(Map<String, dynamic> o) {
    final sub = ['${o['type_name']}', '${o['courier_name']}', '${o['address']}'].where((s) => s.trim().isNotEmpty).join(' · ');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailScreen(id: (o['id'] as num).toInt()))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('${o['number']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                  Tag('${o['status_name']}', hexColor(o['status_color'])),
                  if ('${o['preorder']}'.isNotEmpty) Tag('${o['preorder']}', const Color(0xFF9A5B00)),
                ]),
                const SizedBox(height: 4),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54)),
              ]),
            ),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${o['time']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(money(o['total'] as num), style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ]),
        ),
      ),
    );
  }
}
