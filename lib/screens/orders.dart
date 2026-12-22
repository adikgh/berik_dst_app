import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'home.dart';
import '../widgets/fa.dart';

/// Бір бөлім (Жеткізу, Өзімен, ...), вебтегідей: тақырып, саны, ішкі табтары
class OrdersSection extends StatefulWidget {
  final Section section;

  /// false: жоғарғы жазуды сыртқы бет өзі көрсетеді («Раздача»)
  final bool bar;
  const OrdersSection({super.key, required this.section, this.bar = true});

  @override
  State<OrdersSection> createState() => _OrdersSectionState();
}

class _OrdersSectionState extends State<OrdersSection> {
  int _tab = 0;
  final _seen = {0};

  @override
  Widget build(BuildContext context) {
    final tabs = widget.section.tabs;
    final menu = tabs.length < 2
        ? null
        : SubMenu([for (final t in tabs) (t.$2(), 0)], _tab, (i) => setState(() {
              _tab = i;
              _seen.add(i);
            }), gray: true);
    return Scaffold(
      appBar: widget.bar ? AppBar(title: Text(widget.section.title())) : null,
      body: IndexedStack(index: _tab, children: [for (var i = 0; i < tabs.length; i++) _seen.contains(i) ? OrdersList(sort: tabs[i].$1, tabs: menu) : const SizedBox.shrink()]),
    );
  }
}

/// Курьерлер тізімі (бір рет жүктеліп, сақталады)
class Couriers {
  static List<Map<String, dynamic>>? list;
  static Future<List<Map<String, dynamic>>> load({bool force = false}) async {
    if (list != null && !force) return list!;
    final d = await Api.i.get('couriers');
    list = List<Map<String, dynamic>>.from(d['couriers'] as List);
    return list!;
  }
}

class OrdersList extends StatefulWidget {
  final String sort;
  final Widget? tabs;
  const OrdersList({super.key, required this.sort, this.tabs});

  @override
  State<OrdersList> createState() => _OrdersListState();
}

class _OrdersListState extends State<OrdersList> {
  List<Map<String, dynamic>>? _orders;
  Object? _err;
  int _staff = 0;
  String _staffName = '';
  int _ver = -1;
  Timer? _timer;

  bool get _hasFilter => widget.sort == 'road' || widget.sort == 'history';

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_onPoll);
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    Notifier.i.removeListener(_onPoll);
    super.dispose();
  }

  void _onPoll() {
    if (_ver != Notifier.i.version) _load(quiet: true);
  }

  Future<void> _load({bool quiet = false}) async {
    _ver = Notifier.i.version;
    if (!quiet) setState(() => _err = null);
    try {
      final d = await Api.i.get('orders', {'sort': widget.sort, if (_staff > 0) 'staff': '$_staff'});
      if (!mounted) return;
      setState(() {
        _orders = List<Map<String, dynamic>>.from(d['orders'] as List);
        _err = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (!quiet || _orders == null) setState(() => _err = e);
    }
  }

  Future<void> _pickFilter() async {
    List<Map<String, dynamic>> cs;
    try {
      cs = await Couriers.load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
      return;
    }
    if (!mounted) return;
    final r = await showSheet<Map<String, dynamic>>(
      context,
      (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          SheetRow(icon: Far.userFriends, text: tw('Барлық курьерлер', 'Все курьеры', 'All couriers', 'Barcha kuryerlar', 'Бардык курьерлер'), on: _staff == 0, check: _staff == 0, onTap: () => Navigator.pop(ctx, {'id': 0, 'name': ''})),
          for (final c in cs)
            SheetRow(
              lead: Avatar('${c['name']}', img: '${c['img'] ?? ''}', size: 38, square: true),
              text: '${c['name']}',
              on: _staff == c['id'],
              check: _staff == c['id'],
              onTap: () => Navigator.pop(ctx, c),
            ),
          const SizedBox(height: 12),
        ]),
      ),
    );
    if (r == null) return;
    setState(() {
      _staff = (r['id'] as num).toInt();
      _staffName = '${r['name']}';
      _orders = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = _orders;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.only(bottom: listPad(context).bottom), children: [
        HeadPanel(count: l?.length ?? 0, tabs: widget.tabs, below: [if (_hasFilter) _filter()]),
        if (l == null)
          SizedBox(height: 300, child: Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load)))
        else if (l.isEmpty)
          Padding(padding: const EdgeInsets.all(12), child: EmptyBox(Fal.inbox, tw('Тапсырыс жоқ', 'Заказов нет', 'No orders', 'Buyurtma yo‘q', 'Буйрутма жок')))
        else
          for (final o in l) Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: OrderCard(key: ValueKey(o['id']), order: o, sort: widget.sort, onChanged: _load)),
      ]),
    );
  }

  Widget _filter() {
    final on = _staff > 0;
    return Material(
      color: on ? const Color(0xFFF7FBFE) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? const Color(0xFFCFE3F0) : kLine)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _pickFilter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: on ? kBlue : const Color(0xFFEEF6FB), borderRadius: BorderRadius.circular(11)),
              child: Center(child: Ico(Far.motorcycle, size: 16, color: on ? Colors.white : kBlue)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tw('Курьер бойынша', 'По курьеру', 'By courier', 'Kuryer bo‘yicha', 'Курьер боюнча'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kMuted)),
                Text(on ? _staffName : tw('Барлық курьерлер', 'Все курьеры', 'All couriers', 'Barcha kuryerlar', 'Бардык курьерлер'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ]),
            ),
            const Ico(Far.chevronDown, size: 13, color: kMuted),
          ]),
        ),
      ),
    );
  }
}
