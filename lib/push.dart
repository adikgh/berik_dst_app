// Белгі (token) әдісі: сервер FCM HTTP v1-ге message.token береді (berik_adm: config/push.php)
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';
import 'notify.dart';

/// Программа жабық тұрғанда да келетін хабарламалар (Firebase). Кілті серверден келеді (me.push, berik_adm: config/push.php),
/// сондықтан қосу үшін программаны қайта жинау керек емес. Кілт жоқ болса, ештеңе істемейді: хабарламаны Notifier ашық кезде өзі көрсетеді
class Push {
  Push._();
  static final Push i = Push._();

  /// Телефон Firebase-ке тіркелді ме: онда Notifier өзінен хабарлама шығармайды, екі рет келмесін
  bool live = false;
  String _token = '';
  bool _on = false, _busy = false;

  /// Кірген соң, тіл не дыбыс ауысқанда. conf: me.push
  Future<void> start(Object? conf) async {
    if (_busy || Api.i.token == null) return;
    _busy = true;
    try {
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      final c = conf is Map ? conf[ios ? 'ios' : 'android'] : null;
      if (!kIsWeb && c is Map) await _connect(c, ios);
    } catch (e) {
      debugPrint('push: $e'); // тегін Apple ID-мен орнатылған программада push жоқ, қалғаны жұмыс істей береді
    } finally {
      _busy = false;
    }
    await _send();
  }

  Future<void> _connect(Map c, bool ios) async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: FirebaseOptions(apiKey: '${c['key']}', appId: '${c['app']}', messagingSenderId: '${c['sender']}', projectId: '${c['project']}', iosBundleId: ios ? 'kz.berikpos.berikDst' : null),
      );
    }
    final m = FirebaseMessaging.instance;
    if (!_on) {
      _on = true;
      m.onTokenRefresh.listen((t) {
        _token = t;
        _send();
      });
      // Ашық тұрғанда: iPhone өзі көрсетеді, Android-та біз көрсетеміз. Тізім бірден жаңарады
      FirebaseMessaging.onMessage.listen((x) {
        final n = x.notification;
        if (!ios && n != null) Notifier.i.show(n.title ?? '', n.body ?? '', go: '${x.data['go'] ?? ''}', order: const ['order', 'courier', 'cancel'].contains(x.data['kind']));
        Notifier.i.poke();
      });
      FirebaseMessaging.onMessageOpenedApp.listen((x) => Notifier.i.open('${x.data['go'] ?? ''}'));
      final first = await m.getInitialMessage();
      if (first != null) Notifier.i.open('${first.data['go'] ?? ''}');
    }
    final p = await m.requestPermission();
    if (p.authorizationStatus == AuthorizationStatus.denied) {
      live = false;
      return;
    }
    if (ios) {
      await m.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      // Apple белгісі бірер секунд кешігіп келеді, онсыз Firebase белгісі шықпайды
      for (var n = 0; n < 10 && await m.getAPNSToken() == null; n++) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
    }
    _token = await m.getToken() ?? '';
  }

  /// Телефон белгісі, тілі, дыбысы серверге жазылады. Белгі болмаса да тілі керек: тізімдегі мәтін сол тілде жазылады
  Future<void> _send() async {
    if (Api.i.token == null) return;
    try {
      await Api.i.post('push_reg', {'token': _token, 'os': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android', 'mute': Notifier.i.mute});
      live = _token.isNotEmpty;
    } catch (_) {
      // келесі ашылғанда қайта жіберіледі
    }
  }

  /// Дыбысы өшірілді не қосылды
  Future<void> mute() => _token.isEmpty ? Future.value() : _send();

  /// Аккаунттан шыққанда: бұл телефонға ол адамның хабарламасы енді келмейді
  Future<void> stop() async {
    if (_token.isEmpty) return;
    live = false;
    try {
      await Api.i.post('push_del', {'token': _token});
    } catch (_) {
      // Интернет жоқ: белгінің өзі өшіріледі, сервер оны келесі жіберуде алып тастайды
      try {
        await FirebaseMessaging.instance.deleteToken();
      } catch (_) {}
    }
    _token = '';
  }
}
