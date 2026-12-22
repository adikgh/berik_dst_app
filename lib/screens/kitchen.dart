import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';

/// Кухня: Кезекте (Жаңа → Дайындалуда → Дайын) және бүгін дайын болғандар. Бағасы мен клиент нөмірі жоқ.
class KitchenScreen extends StatefulWidget {
  /// 'queue' не 'ready': Повардың астыңғы мәзірінде бөлек батырма болып тұрса
  final String? only;
  const KitchenScreen({super.key, this.only});

  @override
  State<KitchenScreen> createState() => _KitchenScreenState();
}

class _KitchenScreenState extends State<KitchenScreen> {
  int _tab = 0;
  final _seen = {0};

  @override
  Widget build(BuildContext context) {
    final only = widget.only;
    return Scaffold(
      appBar: AppBar(title: Text(only == null ? tw('Кухня', 'Кухня', 'Kitchen', 'Oshxona', 'Ашкана') : (only == 'queue' ? tw('Кезекте', 'В очереди', 'In line', 'Navbatda', 'Кезекте') : tw('Бүгін дайын', 'Готово сегодня', 'Ready today', 'Bugun tayyor', 'Бүгүн даяр')))),
      body: only != null
          ? _KitchenList(only)
          : IndexedStack(index: _tab, children: [
              for (final (i, k) in const ['queue', 'ready'].indexed)
                _seen.contains(i)
                    ? _KitchenList(k,
                        tabs: SubMenu([(tw('Кезекте', 'В очереди', 'In line', 'Navbatda', 'Кезекте'), 0), (tw('Дайын', 'Готово', 'Ready', 'Tayyor', 'Даяр'), 0)], _tab, (i) => setState(() {
                              _tab = i;
                              _seen.add(i);
                            }), gray: true))
                    : const SizedBox.shrink(),
            ]),
    );
  }
}

class _KitchenList extends StatefulWidget {
  final String sort;
  final Widget? tabs;
  const _KitchenList(this.sort, {this.tabs});

  @override
  State<_KitchenList> createState() => _KitchenListState();
}

class _KitchenListState extends State<_KitchenList> {
  List<Map<String, dynamic>>? _list;
  Object? _err;
  int _skew = 0;
  int _busy = 0;
  Timer? _timer;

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
    if (o['status'] == 2 && !await askSheet(context, title: tw('Тапсырысты қайта «Дайындалуда» күйіне қайтару керек пе?', 'Вернуть заказ в «Готовится»?', 'Move the order back to “Cooking”?', 'Buyurtma «Tayyorlanmoqda» holatiga qaytarilsinmi?', 'Буйрутманы «Даярдалууда» абалына кайтарасызбы?'), text: '№ ${o['number']}', ok: tw('Қайтару', 'Вернуть', 'Move back', 'Qaytarish', 'Кайтаруу'))) return;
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
    final l = _list;
    final mute = Notifier.i.mute;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.only(bottom: listPad(context).bottom), children: [
        HeadPanel(
          count: l?.length ?? 0,
          tabs: widget.tabs,
          side: IconBtn(mute ? Far.volumeMute : Far.volume, mute ? tw('Дыбысын қосу', 'Включить звук', 'Turn sound on', 'Ovozni yoqish', 'Үнүн күйгүзүү') : tw('Дыбысын өшіру', 'Выключить звук', 'Turn sound off', 'Ovozni o‘chirish', 'Үнүн өчүрүү'), () async {
            await Notifier.i.setMute(!mute);
            if (mounted) setState(() {});
          }, bg: mute ? kPill : kGreenBg, color: mute ? kMuted : kGreen),
        ),
        if (l == null)
          SizedBox(height: 300, child: Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load)))
        else if (l.isEmpty)
          Padding(padding: const EdgeInsets.all(12), child: EmptyBox(Fal.inbox, widget.sort == 'queue' ? tw('Кезекте тапсырыс жоқ', 'Очередь пуста', 'No orders in line', 'Navbatda buyurtma yo‘q', 'Кезекте буйрутма жок') : tw('Тапсырыс жоқ', 'Заказов нет', 'No orders', 'Buyurtma yo‘q', 'Буйрутма жок')))
        else
          for (final o in l) Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: _card(o)),
      ]),
    );
  }

  static const _types = {1: Far.car, 2: Far.walking, 3: Far.backpack, 4: Far.utensils};

  Widget _card(Map<String, dynamic> o) {
    final st = (o['status'] as num).toInt();
    // Кухня түстері вебтегідей: Жаңа көк, Дайындалуда сары, Дайын жасыл
    final clr = switch (st) { 1 => const Color(0xFF1F6FB2), 8 => const Color(0xFFE08A00), 2 => kGreen, _ => hexColor(o['status_color']) };
    final at = (o['at'] as num).toInt();
    final ready = (o['ready_at'] as num).toInt();
    final wait = ((ready > 0 ? ready : DateTime.now().millisecondsSinceEpoch ~/ 1000 + _skew) - at) ~/ 60;
    final busy = _busy == o['id'];
    final (wBg, wC) = wait >= 30 ? (kRedBg, kRed) : (wait >= 15 ? (const Color(0xFFFFF3E0), const Color(0xFFB26A00)) : (kPill, kInk));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(height: 3, color: clr),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              NumBox('${o['number']}', clr),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    Tag('${o['type_name']}', kText2, icon: _types[(o['type'] as num?)?.toInt()]),
                    if ('${o['table']}'.isNotEmpty) Tag('${o['table']}', kGreenInk, icon: Far.chair),
                    Tag('${o['status_name']}', clr),
                  ]),
                  Row(children: [
                    Text(hm(at), style: const TextStyle(fontSize: 26, height: 1.25, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: ready > 0
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              const Ico(Far.check, size: 13, color: kGreen),
                              const SizedBox(width: 5),
                              Flexible(child: Text('${hm(ready)} · ${dur(wait)}', style: const TextStyle(fontWeight: FontWeight.w600, color: kGreen))),
                            ])
                          : Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: wBg, borderRadius: BorderRadius.circular(8)),
                              child: Text(dur(wait < 0 ? 0 : wait), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: wC)),
                            ),
                    ),
                  ]),
                ]),
              ),
            ]),
            if ('${o['preorder']}'.isNotEmpty) _note(Far.bell, '${tw('Предзаказ', 'Предзаказ', 'Pre-order', 'Oldindan buyurtma', 'Алдын ала заказ')}: ${o['preorder']}', const Color(0xFFFFF3E0), const Color(0xFFB26A00)),
            const SizedBox(height: 12),
            for (final p in o['items'] as List) ...[
              const Divider(height: 1, color: kLine),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    constraints: const BoxConstraints(minWidth: 34),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(8)),
                    child: Text.rich(TextSpan(text: qtyFmt(p['qty']), children: const [TextSpan(text: ' ×', style: TextStyle(fontSize: 13, color: kMuted))]),
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Padding(padding: const EdgeInsets.only(top: 2), child: Text('${p['name']}', style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w600)))),
                ]),
              ),
            ],
            const Divider(height: 1, color: kLine),
            if ('${o['note']}'.isNotEmpty) _note(Far.commentAltLines, '${o['note']}', const Color(0xFFFFFBE6), const Color(0xFF6B5500)),
            if (st == 1 || st == 8 || st == 2) ...[
              const SizedBox(height: 12),
              Row(children: [
                if (st == 1) ...[_btn(tw('Дайындау', 'Готовить', 'Cook', 'Tayyorlash', 'Даярдоо'), Far.fire, const Color(0xFFFFF3E0), const Color(0xFFB26A00), busy ? null : () => _set(o, 8)), const SizedBox(width: 8)],
                st == 2 ? _btn(tw('Қайтару', 'Вернуть', 'Move back', 'Qaytarish', 'Кайтаруу'), Far.undo, kPill, kMuted, busy ? null : () => _set(o, 8), h: 44) : _btn(tw('Дайын', 'Готово', 'Ready', 'Tayyor', 'Даяр'), Far.check, kGreen, Colors.white, busy ? null : () => _set(o, 2)),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _btn(String s, IconData i, Color bg, Color c, VoidCallback? f, {double h = 52}) => Expanded(
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: Size(0, h), padding: const EdgeInsets.symmetric(horizontal: 12), backgroundColor: bg, foregroundColor: c, textStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w600)),
          onPressed: f,
          icon: Ico(i, size: 17),
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(s)),
        ),
      );

  Widget _note(IconData i, String s, Color bg, Color c) => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: Ico(i, size: 14, color: c)),
          const SizedBox(width: 8),
          Expanded(child: Text(s, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c))),
        ]),
      );
}
