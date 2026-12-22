import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'native.dart';

/// Смена күйі: қай бетте тұрса да бір жерден жаңарып тұрады (бастау беті, «Жұмыс», жоғарғы белгі)
class Shift extends ChangeNotifier {
  Shift._();
  static final Shift i = Shift._();

  Map<String, dynamic>? d;
  Object? err;
  DateTime at = DateTime.now();
  bool always = true;
  bool precise = true;
  Timer? _timer;

  /// «Өткізіп жіберу» басылған уақыт: бастау беті 4 сағаттан кейін ғана қайта шығады
  DateTime? skipAt;

  Map<String, dynamic>? get shift => d?['shift'] as Map<String, dynamic>?;
  bool get on => shift != null;
  List<Map<String, dynamic>> get places => List<Map<String, dynamic>>.from(d?['places'] as List? ?? []);
  int get tasksLeft => (d?['tasks_left'] as num?)?.toInt() ?? 0;

  /// Курьер жұмыс бойы жолда жүреді: шыққаны жазылмайды, тек қайтып келгені кезекке тұрғызады (кезек қосулы болса)
  bool get queue => d?['queue'] == true;
  bool get track => d?['track'] != false;
  bool get watch => track || queue;

  /// Қазір неше минут жұмыста
  int get min {
    final s = shift;
    if (s == null) return 0;
    final now = (d!['now'] as num).toInt() + DateTime.now().difference(at).inSeconds;
    final m = ((now - (s['in'] as num)) / 60).floor();
    return m < 0 ? 0 : m;
  }

  void start() {
    _timer?.cancel();
    load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => load());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    d = null;
    err = null;
    skipAt = null;
  }

  void skip([bool on = true]) {
    skipAt = on ? DateTime.now() : null;
    notifyListeners();
  }

  void resumed() {
    if (_timer == null) return;
    if (skipAt != null && DateTime.now().difference(skipAt!).inHours >= 4) skipAt = null;
    load();
  }

  Future<void> load() async {
    if (Api.i.token == null) return;
    try {
      final r = await Api.i.get('att');
      if (_timer == null) return; // осы арада аккаунттан шығып кеткен
      d = r;
      at = DateTime.now();
      err = null;
      Api.i.onShift.value = on;
      notifyListeners();
      await config();
    } catch (e) {
      err = e;
      notifyListeners();
    }
  }

  /// Аймақтарды iOS-қа беру: шыққан-кіргенін телефонның өзі бақылайды
  Future<void> config() async {
    if (!Native.supported || Api.i.token == null) return;
    try {
      final p = await Native.config(
          places: watch || !on ? places : const [],
          shift: watch && on,
          quiet: queue,
          near: track && on,
          away: shift?['away_now'] == true,
          server: Api.i.server,
          token: Api.i.token!,
          lang: Api.i.lang);
      always = p['always'] == true;
      precise = p['precise'] == true;
      notifyListeners();
    } on PlatformException catch (_) {}
  }
}
