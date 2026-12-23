import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'native.dart';

/// Бастау бетінің тынық әуені (assets/snd/calm1..4.mp3, өзіміз жасадық). Дыбысы әрқашан 15%,
/// қайсысы қосылатыны кірген уақытқа қарай (user 2026-12-23)
class Music {
  Music._();
  static final Music i = Music._();
  static const _vol = .15;

  /// Адам өзі өшірмесе, қосулы; таңдауы есте қалады
  final on = ValueNotifier<bool>(true);
  bool _play = false;

  static int track(int hour) => switch (hour) {
        >= 5 && < 11 => 4, // таң: дала желі
        >= 11 && < 17 => 1, // күндіз: тынық
        >= 17 && < 22 => 2, // кеш: толқын
        _ => 3, // түн
      };

  /// [at]: батырма тынысының секунды, әуен сол жерден басталып, бірге тыныстайды
  Future<void> start(double Function() at) async {
    _play = true;
    on.value = (await SharedPreferences.getInstance()).getBool('music') ?? true;
    if (_play && on.value) await _go(at());
  }

  Future<void> _go(double at) => Native.music(file: 'assets/snd/calm${track(DateTime.now().hour)}.mp3', at: at, volume: _vol);

  Future<void> toggle(double at) async {
    on.value = !on.value;
    on.value ? _go(at) : Native.music();
    await (await SharedPreferences.getInstance()).setBool('music', on.value);
  }

  void stop() {
    _play = false;
    Native.music();
  }
}
