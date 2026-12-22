import 'package:flutter/material.dart';

import '../api.dart';
import '../notify.dart';
import '../t.dart';
import 'account.dart';
import 'orders.dart';
import 'tasks.dart';
import 'work.dart';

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
  int _tasks = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    Notifier.i.addListener(_onPoll);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Notifier.i.removeListener(_onPoll);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _dist) Notifier.i.start();
  }

  /// Раздача бөлімі ашық па (сервер тек Директор, Басқарушы, Раздачаға түрлерін жібереді)
  bool get _dist => ((_me?['types'] as List?) ?? []).isNotEmpty;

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
      if (_dist) Notifier.i.start();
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
    final l = Api.i.lang;
    final orders = Notifier.i.counts.values.fold(0, (a, b) => a + b);
    final tabs = <(Widget, IconData, IconData, String, int)>[
      (
        WorkScreen(key: ValueKey('work-$l'), onTasks: (n) => setState(() => _tasks = n), openTasks: () => setState(() => _idx = 1)),
        Icons.badge_outlined,
        Icons.badge,
        tw('Жұмыс', 'Работа'),
        0
      ),
      (
        TasksScreen(key: ValueKey('tasks-$l'), active: _idx == 1, onLeft: (n) => setState(() => _tasks = n)),
        Icons.checklist_outlined,
        Icons.checklist,
        tw('Тапсырма', 'Задачи'),
        _tasks
      ),
      if (_dist) (RazdachaScreen(key: ValueKey('dist-$l'), types: List<String>.from(_me!['types'] as List)), Icons.delivery_dining_outlined, Icons.delivery_dining, 'Раздача', orders),
      (AccountScreen(me: _me!, onLang: _load, dist: _dist), Icons.more_horiz, Icons.more_horiz, tw('Тағы', 'Ещё'), 0),
    ];
    if (_idx >= tabs.length) _idx = 0;
    return Scaffold(
      body: IndexedStack(index: _idx, children: [for (final t in tabs) t.$1]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _idx,
        backgroundColor: Colors.white,
        onDestinationSelected: (i) => setState(() => _idx = i),
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: Badge(isLabelVisible: t.$5 > 0, label: Text('${t.$5}'), child: Icon(t.$2)),
              selectedIcon: Badge(isLabelVisible: t.$5 > 0, label: Text('${t.$5}'), child: Icon(t.$3)),
              label: t.$4,
            ),
        ],
      ),
    );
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
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0xFFF1F3F0), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        for (var i = 0; i < secs.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _idx = i),
              child: Container(
                height: 38,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(color: i == _idx ? Colors.white : null, borderRadius: BorderRadius.circular(10)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${secs[i].title()}${(cnt[_sortOf[secs[i].key]] ?? 0) > 0 ? ' ${cnt[_sortOf[secs[i].key]]}' : ''}',
                    style: TextStyle(fontSize: 14, fontWeight: i == _idx ? FontWeight.w800 : FontWeight.w500),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final secs = sections.where((s) => widget.types.contains(s.key)).toList();
    if (_idx >= secs.length) _idx = 0;
    return IndexedStack(index: _idx, children: [for (final s in secs) OrdersSection(key: ValueKey(s.key), section: s, title: _switch(secs))]);
  }
}
