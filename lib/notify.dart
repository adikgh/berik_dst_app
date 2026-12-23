import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'push.dart';
import 't.dart';

/// Программа ашық тұрғанда әр 15 секунд сайын /api/?a=poll сұрайды: санауыштар, жаңа тапсырыс, жаңа хабарлама.
/// Жабық тұрғандағы хабарламалар: push.dart (Firebase)
class Notifier {
  Notifier._();
  static final Notifier i = Notifier._();

  final _plugin = FlutterLocalNotificationsPlugin();
  Timer? _timer;
  int _lastId = -1, _noteId = -1;
  Map<String, int> counts = {};

  /// Оқылмаған хабарлама саны
  int notes = 0;

  /// Тапсырыстар өзгерген сайын өседі: тізімдер осыны көріп қайта жүктеледі
  int version = 0;
  final _listeners = <void Function()>[];
  bool _busy = false;

  /// Хабарламаны басқанда ашылатын бет (order:ID, tabel:ID, reqs …). Басты бет дайын болғанша сақталып тұрады
  String? go;
  void Function()? onGo;
  void open(String s) {
    if (s.isEmpty) return;
    go = s;
    onGo?.call();
  }

  /// Жаңа тапсырыс дыбысы өшірулі ме (Кухня бетіндегі батырма)
  bool mute = false;
  Future<void> setMute(bool v) async {
    mute = v;
    await (await SharedPreferences.getInstance()).setBool('mute', v);
    unawaited(Push.i.mute());
  }

  void addListener(void Function() f) => _listeners.add(f);
  void removeListener(void Function() f) => _listeners.remove(f);

  Future<void> init() async {
    mute = (await SharedPreferences.getInstance()).getBool('mute') ?? false;
    const android = AndroidInitializationSettings('@drawable/ic_stat');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestSoundPermission: true,
      requestBadgePermission: true,
    );
    await _plugin.initialize(const InitializationSettings(android: android, iOS: ios), onDidReceiveNotificationResponse: (r) => open(r.payload ?? ''));
    final from = await _plugin.getNotificationAppLaunchDetails();
    if (from?.didNotificationLaunchApp == true) open(from!.notificationResponse?.payload ?? '');
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await a?.requestNotificationsPermission();
    await channels();
  }

  static String get _orders => tw('Жаңа тапсырыстар', 'Новые заказы', 'New orders', 'Yangi buyurtmalar', 'Жаңы буйрутмалар');
  static String get _other => tw('Хабарламалар', 'Уведомления', 'Notifications', 'Xabarlar', 'Билдирүүлөр');

  /// Android: түрлері алдын ала ашылмаса, жабық тұрғанда келген хабарлама үнсіз түседі
  Future<void> channels() async {
    final a = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (a == null) return;
    await a.createNotificationChannel(AndroidNotificationChannel('new_orders', _orders, importance: Importance.max));
    await a.createNotificationChannel(AndroidNotificationChannel('new_orders_mute', '$_orders (${tw('дыбыссыз', 'без звука', 'no sound', 'ovozsiz', 'үнсүз')})', importance: Importance.max, playSound: false));
    await a.createNotificationChannel(AndroidNotificationChannel('main', _other, importance: Importance.high));
  }

  void start() {
    _timer?.cancel();
    _lastId = -1;
    _noteId = -1;
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _tick());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    counts = {};
    notes = 0;
  }

  /// Күтпей, қазір тексеру
  void poke() {
    if (_timer != null) _tick();
  }

  /// Хабарламалар беті ашылды: бәрі оқылды
  void seen() {
    notes = 0;
    _plugin.cancelAll().catchError((_) {});
    _tell();
  }

  void _tell() {
    for (final f in List.of(_listeners)) {
      f();
    }
  }

  Future<void> _tick() async {
    if (_busy || Api.i.token == null) return;
    _busy = true;
    try {
      final d = await Api.i.get('poll');
      final last = (d['last_id'] as num?)?.toInt() ?? 0;
      final c = <String, int>{};
      (d['counts'] as Map? ?? {}).forEach((k, v) => c['$k'] = (v as num).toInt());
      final grew = c.entries.any((e) => e.key != 'req' && e.value > (counts[e.key] ?? 0));
      // курьерге ескі тапсырыс та тағайындалады, сондықтан оған саны өссе жеткілікті
      final mine = (c['courier'] ?? 0) > (counts['courier'] ?? 0);
      if (!Push.i.live && _lastId >= 0 && (mine || (last > _lastId && grew))) {
        await show(tw('Жаңа тапсырыс', 'Новый заказ', 'New order', 'Yangi buyurtma', 'Жаңы буйрутма'), tw('Программаны ашып қараңыз', 'Откройте программу', 'Open the app to see it', 'Ilovani ochib ko‘ring', 'Программаны ачып караңыз'), order: true);
      }
      if (last != _lastId || c.toString() != counts.toString()) version++;
      _lastId = last;
      counts = c;
      notes = (d['notes'] as num?)?.toInt() ?? 0;
      final n = d['note'], id = n is Map ? (n['id'] as num).toInt() : 0;
      if (n is Map && _noteId >= 0 && id > _noteId && !Push.i.live) {
        await show('${n['title']}', '${n['body']}', go: '${n['go']}', order: const ['order', 'courier', 'cancel'].contains(n['kind']));
      }
      if (id > _noteId) _noteId = id;
      _tell();
    } catch (_) {
      // желі уақытша жоқ: келесі жолы қайта тексереді
    } finally {
      _busy = false;
    }
  }

  int _n = 0;
  Future<void> show(String title, String body, {String go = '', bool order = false}) async {
    final off = mute;
    final android = AndroidNotificationDetails(
      order ? (off ? 'new_orders_mute' : 'new_orders') : 'main',
      order ? _orders : _other,
      importance: order ? Importance.max : Importance.high,
      priority: Priority.high,
      playSound: !off,
      styleInformation: BigTextStyleInformation(body),
      color: const Color(0xFF0EA768),
    );
    final ios = DarwinNotificationDetails(presentAlert: true, presentSound: !off, presentBanner: true);
    // Бағытсыз «Жаңа тапсырыс» біреу ғана тұрады, қалғаны жиналады
    await _plugin.show(go.isEmpty ? 1 : 2 + _n++ % 50, title, body, NotificationDetails(android: android, iOS: ios), payload: go);
  }
}
