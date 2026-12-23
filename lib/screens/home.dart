import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../native.dart';
import '../notify.dart';
import '../push.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/bye.dart';
import '../widgets/glass_bar.dart';
import '../widgets/live/card.dart';
import '../widgets/menu_pop.dart';
import '../widgets/ui.dart';
import 'account.dart';
import 'all_orders.dart';
import 'courier.dart';
import 'health.dart';
import 'notes.dart';
import 'order_detail.dart';
import 'payall.dart';
import 'reqs.dart';
import 'tabel.dart';
import 'work.dart';
import 'duty.dart';
import 'kitchen.dart';
import 'orders.dart';
import 'pay.dart';
import 'report.dart';
import 'start.dart';
import 'stat.dart';
import 'tasks.dart';
import 'team.dart';
import 'web_page.dart';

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

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  Map<String, dynamic>? _me;
  Object? _err;
  int _idx = 0;
  final _mini = ValueNotifier(false);

  /// Мәзір үстіндегі ашық терезе: an (Аналитика), rep (Отчет), add («+»). Тек директорда
  String? _pop;
  final _live = LiveCtl();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    Notifier.i.addListener(_onPoll);
    Notifier.i.onGo = _go;
    Shift.i.addListener(_onPoll);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Notifier.i.removeListener(_onPoll);
    Notifier.i.onGo = null;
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
  /// 1.5.0 сервері: хабарлама мен өтініш бар, сондықтан әр 15 секундтағы тексеру барлық рөлге керек
  bool get _new => _me?.containsKey('notes') == true;
  bool get _polls => _new || _secs.any((s) => s != 'team' && s != 'stat' && s != 'tasks');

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
      case 'duty':
        return (BarItem(tw('Смена', 'Смена', 'Shift', 'Smena', 'Смена'), Fal.userClock), () => DutyScreen(key: key));
      case 'report':
        return (BarItem(tw('Отчет', 'Отчёт', 'Report', 'Hisobot', 'Отчет'), Fal.clipboardListCheck), () => ReportScreen(key: key));
      case 'pay':
        return (BarItem(tw('Жалақы', 'Зарплата', 'Salary', 'Ish haqi', 'Айлык'), Fal.wallet), () => PayScreen(key: key));
      case 'pay_all':
        return (BarItem(tw('Жалақы', 'Зарплата', 'Salaries', 'Ish haqi', 'Айлык'), Fal.wallet), () => PayAllScreen(key: key));
      case 'health':
        return (BarItem(tw('Денсаулық', 'Здоровье', 'Health', 'Salomatlik', 'Ден соолук'), Fal.heart), () => HealthScreen(key: key));
      case 'reqs':
        return (BarItem(tw('Өтініштер', 'Заявки', 'Requests', 'Arizalar', 'Арыздар'), Fal.inbox, c['req'] ?? 0), () => ReqsScreen(key: key));
      case 'notes':
        return (BarItem(tw('Хабарламалар', 'Уведомления', 'Notifications', 'Xabarlar', 'Билдирүүлөр'), Far.bell, Notifier.i.notes), () => NotesScreen(key: key));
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

  /// Мәзірде тек адамның негізгі жұмысы, соңғысы «Аккаунт». Жалақы, Тапсырма, қалған бөлімдер «Аккаунт» ішінде (user 2026-12-23).
  /// Директор: вебтегідей Аналитика, Тапсырыс, «+», Отчет, Аккаунт
  List<String> get _tabs {
    if (_web != null) return [for (final s in const ['stat', 'orders']) if (_secs.contains(s)) s];
    if (_admin) return [if (_secs.contains('dist')) 'dist', 'duty', 'report'];
    final l = _split(_secs.where((s) => s != 'tasks').toList()).take(4).toList();
    // «+» дәл ортада тұруы үшін батырма саны жұп болуы керек (Шеф-повар: Кезекте, Дайын, «+», Жалақы, Аккаунт)
    if (_plus.isNotEmpty && l.length.isEven) {
      if (_me?['pay'] == true) {
        l.add('pay');
      } else if (_secs.contains('tasks') && !_courierOnly) {
        l.add('tasks');
      }
    }
    return l;
  }

  List<String> get _more => [
        for (final s in _web != null || _admin ? _secs : _split(_secs.where((s) => s != 'tasks').toList()))
          if (s != 'tasks' && !_tabs.contains(s)) s,
        if (_new && _secs.contains('team')) 'health',
        if (_me?['pay'] == true && !_tabs.contains('pay')) 'pay',
        if (_me?['pay_all'] == true) 'pay_all',
        if (_secs.contains('tasks') && !_courierOnly && !_tabs.contains('tasks')) 'tasks',
        if (_new && (_att || _me?['pay_all'] == true)) 'reqs',
        if (_new) 'notes',
      ];

  /// Директордың вебтегі мәзірі (1.4.0). Ескі сервер жібермейді, онда бұрынғыдай бөлімдер шығады
  Map<String, dynamic>? get _web => _me?['web'] is Map && _secs.contains('stat') && _secs.contains('orders') ? Map<String, dynamic>.from(_me!['web'] as Map) : null;

  /// «+» тізімі: директордікі веб мәзірінің ішінде, Админ мен Шеф-повардікі бөлек келеді (сервер: config/qa.php)
  List<WebItem?> get _plus => WebItem.list(_web == null ? _me!['add'] : _web!['add']);

  /// Админ (user 2026-12-23): бірінші болып Раздача ашылады, қасында Смена мен Отчет
  bool get _admin => _me?['admin'] == true;

  /// Курьерге тапсырма берілмейді (user 2026-12-23)
  bool get _courierOnly => _secs.where((s) => s != 'tasks').join() == 'courier';

  /// Хабарлама басылғанда оның беті ашылады (berik_adm: config/push.php go)
  void _go() {
    final go = Notifier.i.go;
    if (go == null || _me == null || !mounted) return;
    Notifier.i.go = null;
    final p = go.split(':'), id = p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0;
    final Widget? w = switch (p[0]) {
      'order' when id > 0 && _secs.any((s) => s == 'orders' || s == 'dist' || s == 'kitchen') => OrderDetailScreen(id: id),
      'courier' => const CourierScreen(),
      'tabel' when id > 0 && _secs.contains('team') => PersonScreen(id: id),
      'health' when _secs.contains('team') => const HealthScreen(),
      'reqs' => const ReqsScreen(),
      'tasks' => const TasksScreen(),
      'team' when _secs.contains('team') => const TeamScreen(),
      'pay' when _me?['pay'] == true => const PayScreen(),
      // Смена басталмаған болса, бастау беті онсыз да ашық тұр
      'att' => _att && Shift.i.on ? const WorkScreen() : null,
      _ => null,
    };
    if (w != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
  }

  void _onPoll() {
    if (mounted) setState(() {});
  }

  /// Терезе ашық кезде аватар карточкасының WebView-і ұйықтайды (card.dart LiveCtl.sleep)
  void _setPop(String? v) {
    if (_pop == v) v = null;
    _mini.value = false;
    _live.sleep(v != null);
    setState(() => _pop = v);
  }

  Pop? _popOf(Map<String, dynamic>? w) => switch (_pop) {
        'an' => Pop(tw('Аналитика', 'Аналитика', 'Analytics', 'Analitika', 'Аналитика'), [WebItem('stat', tw('Статистика', 'Статистика', 'Statistics', 'Statistika', 'Статистика'), Fal.chartLine), null, ...WebItem.list(w?['an'])], on: _idx == 0 ? 'stat' : ''),
        'rep' => Pop(tw('Отчет', 'Отчёт', 'Report', 'Hisobot', 'Отчет'), WebItem.list(w?['rep'])),
        'add' => Pop('', _plus, add: true),
        _ => null,
      };

  Future<void> _openWeb(WebItem x) async {
    final add = _pop == 'add' || (_web == null && _plus.any((p) => p?.key == x.key));
    if (_pop != null) _setPop(null);
    if (x.key == 'stat') return setState(() => _idx = 0);
    // Жалақының өз беті бар: іздеу, қосынды, әр адамдыкі
    if (x.key == 'zp' && _me?['pay_all'] == true) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PayAllScreen()));
      return;
    }
    await WebScreen.open(context, x.key, x.title, add: add);
    // Санауыштар (Закуп, Себес) сол бетте өзгерген болуы мүмкін
    try {
      final d = await Api.i.get('me');
      if (mounted) setState(() => _me = d);
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final d = await Api.i.get('me');
      Api.i.city = '${(d['company'] as Map?)?['city'] ?? 'shymkent'}';
      if (!mounted) return;
      setState(() => _me = d);
      Bye.mine = Bye.of(_secs);
      if (_att) {
        Shift.i.start();
      } else {
        Api.i.onShift.value = false;
        await Native.clear();
      }
      Notifier.i.notes = (d['notes'] as num?)?.toInt() ?? 0;
      if (_polls) Notifier.i.start();
      if (_new) unawaited(Push.i.start(d['push']));
      unawaited(Notifier.i.channels().catchError((_) {})); // тіл ауысса, атауы да ауысады
      _go();
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  /// Бір ғана таңдау болса (Шеф-повар), терезе шықпай бірден ашылады
  void _onPlus() {
    final l = _plus.whereType<WebItem>().toList();
    if (l.length == 1) {
      unawaited(_openWeb(l.first));
    } else {
      _setPop('add');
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
    final web = _web, plus = _plus.isNotEmpty;
    final tabs = [for (final s in _tabs) _sec(s)], more = [for (final s in _more) _sec(s)];
    if (_idx > tabs.length) _idx = 0;
    final account = AccountScreen(
      me: _me!,
      live: _live,
      more: more,
      dish: WebItem.list(web?['dish']).whereType<WebItem>().toList(),
      set: WebItem.list(web?['set']).whereType<WebItem>().toList(),
      onWeb: _openWeb,
      dist: _types.isNotEmpty && _secs.contains('dist'),
      att: _att,
      onLang: _load,
      onStart: () {
        _idx = 0; // бастаған соң адамның өз жұмысы ашылсын
        Shift.i.skip(false);
      },
    );
    final left = web == null && !_admin ? more.fold(0, (a, s) => a + s.$1.badge) : (_att ? Shift.i.tasksLeft : 0) + Notifier.i.notes + (_new ? Notifier.i.counts['req'] ?? 0 : 0);
    final items = [
      for (final t in tabs) t.$1,
      if (web != null) BarItem(tw('Отчет', 'Отчёт', 'Report', 'Hisobot', 'Отчет'), Far.poll),
      BarItem(tw('Аккаунт', 'Аккаунт', 'Account', 'Akkaunt', 'Аккаунт'), Fal.user, left),
    ];
    return PopScope(
      canPop: _pop == null,
      onPopInvokedWithResult: (done, _) => done || _pop == null ? null : _setPop(null),
      child: Scaffold(
        extendBody: true,
        body: Stack(fit: StackFit.expand, children: [
          NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: IndexedStack(index: _idx, children: [for (final (i, w) in [for (final t in tabs) t.$2(), account].indexed) TickerMode(enabled: i == _idx, child: w)]),
          ),
          if (plus || web != null) PopLayer(pop: _popOf(web), onTap: _openWeb, onClose: () => _setPop(null)),
        ]),
        bottomNavigationBar: ValueListenableBuilder<bool>(
          valueListenable: _mini,
          builder: (_, mini, __) => GlassBar(
            items: items,
            // Отчет өз беті жоқ, тек терезе: ашық тұрғанда ғана белгіленеді
            index: switch (_pop) { 'an' => 0, 'rep' => 2, _ => web != null && _idx == tabs.length ? items.length - 1 : _idx },
            mini: mini,
            onPlus: plus ? _onPlus : null,
            plusOpen: _pop == 'add',
            onTap: (i) {
              if (web != null && i == 0) return _setPop('an');
              if (web != null && i == tabs.length) return _setPop('rep');
              _mini.value = false;
              if (_pop != null) _setPop(null);
              setState(() => _idx = i > tabs.length ? tabs.length : i);
            },
          ),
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
