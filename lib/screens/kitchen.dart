import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'work.dart';

/// Кухня: Кезекте (Жаңа → Дайындалуда → Дайын) және бүгін дайын болғандар. Бағасы мен клиент нөмірі жоқ.
class KitchenScreen extends StatelessWidget {
  const KitchenScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(tw('Кухня', 'Кухня'), style: const TextStyle(fontWeight: FontWeight.w800)),
            actions: const [ShiftChip()],
            bottom: SubTabs([(tw('Кезекте', 'В очереди'), Notifier.i.counts['kitchen'] ?? 0), (tw('Дайын', 'Готово'), 0)]),
          ),
          body: const TabBarView(children: [_KitchenList('queue'), _KitchenList('ready')]),
        ),
      );
}

class _KitchenList extends StatefulWidget {
  final String sort;
  const _KitchenList(this.sort);

  @override
  State<_KitchenList> createState() => _KitchenListState();
}

class _KitchenListState extends State<_KitchenList> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>>? _list;
  Object? _err;
  int _skew = 0;
  int _busy = 0;
  Timer? _timer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_load);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    Notifier.i.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await Api.i.get('kitchen', {'sort': widget.sort});
      if (!mounted) return;
      setState(() {
        _list = List<Map<String, dynamic>>.from(d['orders'] as List);
        _skew = (d['now'] as num).toInt() - DateTime.now().millisecondsSinceEpoch ~/ 1000;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  Future<void> _set(Map<String, dynamic> o, int st) async {
    if (_busy != 0) return;
    setState(() => _busy = (o['id'] as num).toInt());
    try {
      await Api.i.post('kitchen_st', {'id': o['id'], 'st': st});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    await _load();
    if (mounted) setState(() => _busy = 0);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = _list;
    if (l == null) return Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load));
    return RefreshIndicator(
      onRefresh: _load,
      child: l.isEmpty
          ? EmptyBox(Icons.soup_kitchen_outlined, widget.sort == 'queue' ? tw('Кезекте тапсырыс жоқ', 'Очередь пуста') : tw('Бүгін дайын болғаны жоқ', 'Сегодня готовых нет'))
          : ListView.separated(
              padding: listPad(context),
              itemCount: l.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _card(l[i]),
            ),
    );
  }

  Widget _card(Map<String, dynamic> o) {
    final st = (o['status'] as num).toInt();
    final clr = hexColor(o['status_color']);
    final at = (o['at'] as num).toInt();
    final ready = (o['ready_at'] as num).toInt();
    final wait = ((ready > 0 ? ready : DateTime.now().millisecondsSinceEpoch ~/ 1000 + _skew) - at) ~/ 60;
    final busy = _busy == o['id'];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(border: Border(left: BorderSide(color: clr, width: 5))),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${o['number']}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.1)),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                Tag('${o['type_name']}', const Color(0xFF545A56)),
                if ('${o['table']}'.isNotEmpty) Tag('${o['table']}', const Color(0xFF08794B)),
                Tag('${o['status_name']}', clr),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(hm(at), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text(ready > 0 ? '${hm(ready)} · ${dur(wait)}' : dur(wait < 0 ? 0 : wait),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ready == 0 && wait >= 30 ? const Color(0xFFC93A3A) : Colors.black54)),
            ]),
          ]),
          if ('${o['preorder']}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('${tw('Предзаказ', 'Предзаказ')}: ${o['preorder']}', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF9A5B00))),
            ),
          const SizedBox(height: 10),
          for (final p in o['items'] as List)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 40, child: Text(qtyFmt(p['qty']), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kGreen))),
                Expanded(child: Text('${p['name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
              ]),
            ),
          if ('${o['note']}'.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(10)),
              child: Text('${o['note']}', style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          if (st == 1 || st == 8 || st == 2) ...[
            const SizedBox(height: 12),
            Row(children: [
              if (st == 1) ...[
                Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: busy ? null : () => _set(o, 8), child: Text(tw('Дайындау', 'Готовить')))),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: st == 2
                    ? OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: busy ? null : () => _set(o, 8), child: Text(tw('Кезекке қайтару', 'Вернуть в очередь')))
                    : FilledButton(onPressed: busy ? null : () => _set(o, 2), child: Text(tw('Дайын', 'Готово'))),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
