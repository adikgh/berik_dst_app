import 'package:flutter/material.dart';

import '../api.dart';
import '../native.dart';
import '../notify.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/ui.dart';
import 'account.dart';
import 'all_orders.dart';
import 'courier.dart';
import 'kitchen.dart';
import 'orders.dart';
import 'start.dart';
import 'stat.dart';
import 'tasks.dart';
import 'team.dart';

/// Раздача ішіндегі тапсырыс түрлері
class Section {
  final String key;
  final IconData icon;
  final String Function() title;
  final List<(String, String Function())> tabs; // (sort, атауы)
  const Section(this.key, this.icon, this.title, this.tabs);
}

final sections = <Section>[
  Section('delivery', Icons.directions_car_outlined, () => tw('Жеткізу', 'Доставка'), [
    ('new', () => tw('Жаңа', 'Новые')),
    ('road', () => tw('Жолда', 'В пути')),
    ('history', () => tw('Аяқталған', 'Завершённые')),
  ]),
  Section('yourself', Icons.directions_walk, () => tw('Өзімен', 'Собой'), [
    ('myself', () => tw('Жаңа', 'Новые')),
    ('myself_yes', () => tw('Тапсырылған', 'Выданные')),
  ]),
  Section('service', Icons.backpack_outlined, () => tw('Сервис', 'Сервис'), [
    ('service', () => tw('Жаңа', 'Новые')),
    ('service_yes', () => tw('Берілген', 'Выданные')),
  ]),
  Section('coffee', Icons.restaurant_outlined, () => tw('Кафе', 'Кафе'), [
    ('coffee', () => tw('Кафе', 'Кафе')),
  ]),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  Map<String, dynamic>? _me;
  Object? _err;
  int _idx = 0;
  final _mini = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    Notifier.i.addListener(_onPoll);
    Shift.i.addListener(_onPoll);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Notifier.i.removeListener(_onPoll);
    Shift.i.removeListener(_onPoll);
    Shift.i.stop();
    _mini.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) return;
    if (_polls) Notifier.i.start();
    Shift.i.resumed();
  }

  /// Осы адамның рөліне ашық бөлімдер, реті серверден келеді (berik_adm: api/roles_map.php)
  List<String> get _secs {
    final l = [
      for (final s in (_me?['sections'] as List?) ?? const [])
        if (_known.contains('$s') && ('$s' != 'dist' || _types.isNotEmpty)) '$s'
    ];
    // Ескі сервер 'tasks' жібермейді
    return !_att || l.contains('tasks') ? l : [...l, 'tasks'];
  }

  static const _known = ['stat', 'team', 'orders', 'dist', 'kitchen', 'courier', 'tasks'];
  List<String> get _types => List<String>.from((_me?['types'] as List?) ?? const []);
  bool get _polls => _secs.any((s) => s != 'team' && s != 'stat' && s != 'tasks');

  /// Директордан бет те, локация да сұралмайды
  bool get _att => _me?['att'] != false;

  (BarItem, Widget Function()) _sec(String s) {
    final c = Notifier.i.counts;
    final key = ValueKey('$s-${Api.i.lang}');
    switch (s) {
      case 'stat':
        return (BarItem(tw('Статистика', 'Статистика'), Icons.bar_chart_outlined, Icons.bar_chart, 'chart.bar.fill'), () => StatScreen(key: key));
      case 'team':
        return (BarItem(tw('Команда', 'Команда'), Icons.groups_outlined, Icons.groups, 'person.2.fill'), () => TeamScreen(key: key));
      case 'tasks':
        return (BarItem(tw('Тапсырма', 'Задачи'), Icons.checklist_outlined, Icons.checklist, 'checklist', Shift.i.tasksLeft), () => TasksScreen(key: key));
      case 'orders':
        return (BarItem(tw('Тапсырыстар', 'Заказы'), Icons.receipt_long_outlined, Icons.receipt_long, 'list.bullet.rectangle.fill', c['orders'] ?? 0), () => AllOrdersScreen(key: key));
      case 'kitchen':
        return (BarItem(tw('Кухня', 'Кухня'), Icons.soup_kitchen_outlined, Icons.soup_kitchen, 'flame.fill', c['kitchen'] ?? 0), () => KitchenScreen(key: key));
      case 'courier':
        return (BarItem(tw('Жеткізу', 'Доставка'), Icons.two_wheeler_outlined, Icons.two_wheeler, 'bicycle', c['courier'] ?? 0), () => CourierScreen(key: key));
      default:
        final n = ['new', 'myself', 'service', 'coffee'].fold(0, (a, k) => a + (c[k] ?? 0));
        return (BarItem(tw('Раздача', 'Раздача'), Icons.shopping_bag_outlined, Icons.shopping_bag, 'bag.fill', n), () => RazdachaScreen(key: key, types: _types));
    }
  }

  void _onPoll() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final d = await Api.i.get('me');
      Api.i.city = '${(d['company'] as Map?)?['city'] ?? 'shymkent'}';
      if (!mounted) return;
      setState(() => _me = d);
      if (_att) {
        Shift.i.start();
      } else {
        Api.i.onShift.value = false;
        await Native.clear();
      }
      if (_polls) Notifier.i.start();
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_me == null) {
      return Scaffold(
        body: Center(
          child: _err == null
              ? const CircularProgressIndicator()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(errText(_err!)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: Text(tw('Қайталау', 'Повторить'))),
                  if ('$_err' != 'network')
                    TextButton(
                      onPressed: () async {
                        await Api.i.logout();
                        Api.i.onLogout?.call();
                      },
                      child: Text(tw('Шығу', 'Выйти')),
                    ),
                ]),
        ),
      );
    }
    if (_att) {
      final w = Shift.i;
      if (w.d == null && w.err == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      if (w.d != null && !w.on && w.skipAt == null) return StartScreen(key: ValueKey('start-${Api.i.lang}'), me: _me!);
    }
    // Мәзірде ең көбі 4 батырма: алғашқы 3 бөлім осында, қалғаны «Тағы» ішінде. Реті лауазымға қарай серверден келеді.
    // Тапсырма «Тағы» ішінде тұрады, тек басқа бөлімі жоқ адамда ғана мәзірге шығады
    final keys = _secs.where((s) => s != 'tasks').toList();
    final task = _secs.contains('tasks') ? _sec('tasks') : null;
    final secs = keys.isEmpty && task != null ? [task] : [for (final s in keys) _sec(s)];
    final more = secs.skip(3).toList();
    final inMore = keys.isEmpty ? null : task;
    final tabs = <(BarItem, Widget)>[
      for (final s in secs.take(3)) (s.$1, s.$2()),
      (
        BarItem(tw('Тағы', 'Ещё'), Icons.more_horiz, Icons.more_horiz, 'ellipsis', more.fold(inMore?.$1.badge ?? 0, (a, s) => a + s.$1.badge)),
        AccountScreen(me: _me!, onLang: _load, dist: _types.isNotEmpty, att: _att, more: more, task: inMore),
      ),
    ];
    if (_idx >= tabs.length) _idx = 0;
    return Scaffold(
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: IndexedStack(index: _idx, children: [for (final t in tabs) t.$2]),
      ),
      bottomNavigationBar: ValueListenableBuilder<bool>(
        valueListenable: _mini,
        builder: (_, mini, __) => GlassBar(
          items: [for (final t in tabs) t.$1],
          index: _idx,
          mini: mini,
          onTap: (i) {
            _mini.value = false;
            setState(() => _idx = i);
          },
        ),
      ),
    );
  }

  double _moved = 0;

  /// Төмен сырғытса мәзір кішірейеді, жоғары сырғытса не басына жетсе қайта үлкейеді
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) _moved = 0;
    if (n is ScrollUpdateNotification && n.scrollDelta != null) {
      final m = n.metrics;
      if (m.pixels <= m.minScrollExtent + 8) {
        _mini.value = false;
      } else if (m.pixels < m.maxScrollExtent) {
        // серіппеленіп қайтқаны саналмайды
        final d = n.scrollDelta!;
        _moved = d.sign == _moved.sign ? _moved + d : d;
        if (_moved > 14) _mini.value = true;
        if (_moved < -14) _mini.value = false;
      }
    }
    return false;
  }
}

/// Раздача бөлімі: жоғарыда тапсырыс түрін ауыстырғыш
class RazdachaScreen extends StatefulWidget {
  final List<String> types;
  const RazdachaScreen({super.key, required this.types});

  @override
  State<RazdachaScreen> createState() => _RazdachaScreenState();
}

class _RazdachaScreenState extends State<RazdachaScreen> {
  static const _sortOf = {'delivery': 'new', 'yourself': 'myself', 'service': 'service', 'coffee': 'coffee'};
  int _idx = 0;

  Widget _switch(List<Section> secs) {
    if (secs.length == 1) return Text(secs.first.title(), style: const TextStyle(fontWeight: FontWeight.w800));
    final cnt = Notifier.i.counts;
    return SubMenu([for (final s in secs) (s.title(), cnt[_sortOf[s.key]] ?? 0)], _idx, (i) => setState(() => _idx = i));
  }

  @override
  Widget build(BuildContext context) {
    final secs = sections.where((s) => widget.types.contains(s.key)).toList();
    if (_idx >= secs.length) _idx = 0;
    return IndexedStack(index: _idx, children: [for (final s in secs) OrdersSection(key: ValueKey(s.key), section: s, title: _switch(secs))]);
  }
}
