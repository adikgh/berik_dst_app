import 'package:flutter/material.dart';

import '../api.dart';
import '../native.dart';
import '../notify.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/ui.dart';
import 'more.dart';
import 'all_orders.dart';
import 'courier.dart';
import 'kitchen.dart';
import 'orders.dart';
import 'pay.dart';
import 'start.dart';
import 'stat.dart';
import 'tasks.dart';
import 'team.dart';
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
  Section('delivery', Fal.car, () => tw('Жеткізу', 'Доставка', 'Delivery', 'Yetkazish', 'Жеткирүү'), [
    ('new', () => tw('Жаңа', 'Новые', 'New', 'Yangi', 'Жаңы')),
    ('road', () => tw('Жолда', 'В пути', 'On the way', 'Yo‘lda', 'Жолдо')),
    ('history', () => tw('Аяқталған', 'Завершённые', 'Completed', 'Tugagan', 'Аяктаган')),
  ]),
  Section('yourself', Fal.walking, () => tw('Өзімен', 'Собой', 'Pickup', 'Olib ketish', 'Өзү менен'), [
    ('myself', () => tw('Жаңа', 'Новые', 'New', 'Yangi', 'Жаңы')),
    ('myself_yes', () => tw('Тапсырылған', 'Выданные', 'Picked up', 'Topshirilgan', 'Тапшырылган')),
  ]),
  Section('coffee', Fal.utensils, () => tw('Кафе', 'Кафе', 'Cafe', 'Kafe', 'Кафе'), [
    ('coffee', () => tw('Кафе', 'Кафе', 'Cafe', 'Kafe', 'Кафе')),
  ]),
  Section('service', Fal.backpack, () => tw('Сервис', 'Сервис', 'Service', 'Servis', 'Сервис'), [
    ('service', () => tw('Жаңа', 'Новые', 'New', 'Yangi', 'Жаңы')),
    ('service_yes', () => tw('Берілген', 'Выданные', 'Served', 'Berilgan', 'Берилген')),
  ]),
];

/// Мәзір батырмасы мен оның беті
typedef Entry = (BarItem, Widget Function());

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  Map<String, dynamic>? _me;
  Object? _err;
  int _idx = 0;
  final _mini = ValueNotifier(false);

  /// «Тағы» терезесі: 0 жабық, 1 ашық
  late final _more = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));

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
    _more.dispose();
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

  Entry _sec(String s) {
    final c = Notifier.i.counts;
    final key = ValueKey('$s-${Api.i.lang}');
    switch (s) {
      case 'stat':
        return (BarItem(tw('Аналитика', 'Аналитика', 'Analytics', 'Analitika', 'Аналитика'), Fal.chartPie), () => StatScreen(key: key));
      case 'team':
        return (BarItem(tw('Команда', 'Команда', 'Team', 'Jamoa', 'Команда'), Fal.users), () => TeamScreen(key: key));
      case 'tasks':
        return (BarItem(tw('Тапсырма', 'Задачи', 'Tasks', 'Vazifalar', 'Тапшырма'), Fal.tasks, Shift.i.tasksLeft), () => TasksScreen(key: key));
      case 'orders':
        return (BarItem(tw('Тапсырыс', 'Заказы', 'Orders', 'Buyurtma', 'Буйрутма'), Fal.receipt, c['orders'] ?? 0), () => AllOrdersScreen(key: key));
      case 'kitchen':
        return (BarItem(tw('Кухня', 'Кухня', 'Kitchen', 'Oshxona', 'Ашкана'), Fal.fire, c['kitchen'] ?? 0), () => KitchenScreen(key: key));
      case 'queue':
        return (BarItem(tw('Кезекте', 'В очереди', 'In line', 'Navbatda', 'Кезекте'), Fal.fire, c['kitchen'] ?? 0), () => KitchenScreen(key: key, only: 'queue'));
      case 'ready':
        return (BarItem(tw('Дайын', 'Готово', 'Ready', 'Tayyor', 'Даяр'), Fal.checkCircle), () => KitchenScreen(key: key, only: 'ready'));
      case 'courier':
        return (BarItem(tw('Жеткізу', 'Доставка', 'Delivery', 'Yetkazish', 'Жеткирүү'), Fal.motorcycle, c['courier'] ?? 0), () => CourierScreen(key: key));
      case 'courier_queue':
        return (BarItem(tw('Кезек', 'Очередь', 'Queue', 'Navbat', 'Кезек'), Fal.listOl), () => CourierScreen(key: key, page: CourierPage.queue));
      case 'courier_done':
        return (BarItem(tw('Тарих', 'История', 'History', 'Tarix', 'Тарых'), Fal.history), () => CourierScreen(key: key, page: CourierPage.history));
      case 'pay':
        return (BarItem(tw('Жалақы', 'Зарплата', 'Salary', 'Ish haqi', 'Айлык'), Fal.wallet), () => PayScreen(key: key));
      case 'work':
        return (BarItem(tw('Жұмыс', 'Работа', 'Work', 'Ish', 'Жумуш'), Fal.calendarCheck), () => WorkScreen(key: key));
      case 'dist':
        final n = ['new', 'myself', 'service', 'coffee'].fold(0, (a, k) => a + (c[k] ?? 0));
        return (BarItem(tw('Раздача', 'Раздача', 'Dispatch', 'Tarqatish', 'Таратуу'), Fal.conciergeBell, n), () => RazdachaScreen(key: key, types: _types));
      default: // Раздача адамында әр тапсырыс түрі бөлек тұрады
        final t = sections.firstWhere((x) => x.key == s);
        return (BarItem(t.title(), t.icon, c[_sortOf[s]] ?? 0), () => OrdersSection(key: key, section: t));
    }
  }

  /// Бір ғана бөлімі бар адамға соның ішкі беттері тікелей мәзірге шығады, вебтегідей:
  /// Раздача: Жеткізу, Өзімен, Кафе, Сервис; Кухня: Кезекте, Дайын; Курьер: Жеткізу, Кезек, Тарих
  List<String> _split(List<String> l) {
    if (l.length != 1) return l;
    return switch (l.first) {
      'dist' => [for (final s in sections) if (_types.contains(s.key)) s.key],
      'kitchen' => ['queue', 'ready'],
      'courier' => ['courier', if (_me?['queue'] == true) 'courier_queue', 'courier_done'],
      _ => l,
    };
  }

  /// Мәзірде 5 батырма, соңғысы «Тағы» (user 2026-12-23). Алдымен адамның өз бөлімдері, бос орынға Жалақы, Тапсырма, Жұмыс шығады,
  /// сыймағаны «Тағы» ішінде тұрады
  static const _slots = 4;
  List<String> get _keys => [
        ..._split(_secs.where((s) => s != 'tasks').toList()),
        if (_me?['pay'] == true) 'pay',
        if (_secs.contains('tasks')) 'tasks',
        if (_att) 'work',
      ];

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
                  FilledButton(onPressed: _load, child: Text(tw('Қайталау', 'Повторить', 'Retry', 'Qaytarish', 'Кайталоо'))),
                  if ('$_err' != 'network')
                    TextButton(
                      onPressed: () async {
                        await Api.i.logout();
                        Api.i.onLogout?.call();
                      },
                      child: Text(tw('Шығу', 'Выйти', 'Log out', 'Chiqish', 'Чыгуу')),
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
    final all = [for (final s in _keys) _sec(s)];
    final tabs = all.take(_slots).toList();
    final more = all.skip(_slots).toList();
    if (_idx >= tabs.length) _idx = 0;
    final items = [for (final t in tabs) t.$1, BarItem(tw('Тағы', 'Ещё', 'More', 'Yana', 'Дагы'), Fal.bars, more.fold(0, (a, s) => a + s.$1.badge))];
    return AnimatedBuilder(
      animation: _more,
      builder: (_, pages) {
        final open = _more.value > 0 && _more.status != AnimationStatus.reverse;
        return PopScope(
          canPop: _more.value == 0,
          onPopInvokedWithResult: (_, __) => _more.reverse(),
          child: Scaffold(
            extendBody: true,
            body: Stack(children: [
              pages!,
              if (_more.value > 0) MoreSheet(_more, me: _me!, more: more, dist: _types.isNotEmpty && _secs.contains('dist'), att: _att, onLang: _load),
            ]),
            bottomNavigationBar: ValueListenableBuilder<bool>(
              valueListenable: _mini,
              builder: (_, mini, __) => GlassBar(
                items: items,
                index: open ? tabs.length : _idx,
                mini: mini,
                onTap: (i) {
                  _mini.value = false;
                  if (i == tabs.length) {
                    open ? _more.reverse() : _more.forward();
                    return;
                  }
                  _more.reverse();
                  setState(() => _idx = i);
                },
              ),
            ),
          ),
        );
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: IndexedStack(index: _idx, children: [for (final t in tabs) t.$2()]),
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

/// Тапсырыс түрі → серверден келетін санауыш
const _sortOf = {'delivery': 'new', 'yourself': 'myself', 'service': 'service', 'coffee': 'coffee'};

/// Раздача бөлімі (Директор, Админ, Менеджер): бір бетте барлық тапсырыс түрі
class RazdachaScreen extends StatefulWidget {
  final List<String> types;
  const RazdachaScreen({super.key, required this.types});

  @override
  State<RazdachaScreen> createState() => _RazdachaScreenState();
}

class _RazdachaScreenState extends State<RazdachaScreen> {
  int _idx = 0;
  final _seen = {0};

  @override
  Widget build(BuildContext context) {
    final secs = sections.where((s) => widget.types.contains(s.key)).toList();
    if (_idx >= secs.length) _idx = 0;
    final cnt = Notifier.i.counts;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Раздача', 'Раздача', 'Dispatch', 'Tarqatish', 'Таратуу'))),
      body: Column(children: [
        if (secs.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: SubMenu([for (final s in secs) (s.title(), cnt[_sortOf[s.key]] ?? 0)], _idx, (i) => setState(() {
                  _idx = i;
                  _seen.add(i);
                })),
          ),
        Expanded(
          child: IndexedStack(index: _idx, children: [
            for (var i = 0; i < secs.length; i++) _seen.contains(i) ? OrdersSection(key: ValueKey(secs[i].key), section: secs[i], bar: false) : const SizedBox.shrink(),
          ]),
        ),
      ]),
    );
  }
}
