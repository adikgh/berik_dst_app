import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// iPhone-ның өз мүмкіндіктері (ios/Runner/AttChannel.swift): бет камерасы, дәл орын, жұмыс аймағын бақылау.
/// Android-та әзірге жоқ.
class Native {
  static const _ch = MethodChannel('berik/att');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<Map<String, dynamic>> _call(String m, [Map<String, dynamic>? a]) async {
    final r = await _ch.invokeMethod<Map<Object?, Object?>>(m, a);
    return Map<String, dynamic>.from(r ?? const {});
  }

  /// iOS 26+: төменгі мәзірді жүйенің өзі шыны етіп салады
  static Future<bool> glass() async {
    if (!supported) return false;
    try {
      return (await _call('glass'))['on'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Таңдалған тақырып (auto, light, dark): жүйенің өз терезелері мен төменгі шыны мәзір де соған ауысады
  static Future<void> look(String mode) async {
    if (!supported) return;
    try {
      await _call('look', {'mode': mode});
    } catch (_) {}
  }

  /// Бастау бетінің әуені: [file] жайлап қосылады, null болса жайлап басылып тоқтайды
  static Future<void> music({String? file, double at = 0, double volume = 0}) async {
    if (!supported) return;
    try {
      await _call('music', {if (file != null) 'file': file, 'at': at, 'volume': volume});
    } catch (_) {}
  }

  /// Бет түсіру: {vec: 128 сан, photo: base64 (тек тіркегенде)}. Адам өзі жапса null.
  static Future<Map<String, dynamic>?> face({required bool enroll, required String lang}) async {
    final r = await _call('face', {'enroll': enroll, 'lang': lang});
    return r['cancel'] == true ? null : r;
  }

  /// Қазіргі орын: {lat, lon, acc, mock}
  static Future<Map<String, dynamic>> locate() => _call('locate');

  /// Аймақтарды бақылау баптауы. Қайтарады: {always, precise}
  static Future<Map<String, dynamic>> config({
    required List<Map<String, dynamic>> places,
    required bool shift,
    required bool near,
    required String server,
    required String token,
    required String lang,
  }) =>
      _call('config', {'places': places, 'shift': shift, 'near': near, 'server': server, 'token': token, 'lang': lang});

  /// «Әрдайым» рұқсатын сұрау (бір рет сұралады, кейін Баптаулар ашылады)
  static Future<Map<String, dynamic>> askAlways() => _call('askAlways');

  static Future<void> openSettings() async {
    if (supported) await _call('openSettings');
  }

  /// Шыққанда: бақылау тоқтайды, телефондағы дерек өшеді
  static Future<void> clear() async {
    if (!supported) return;
    try {
      await _call('clear');
    } catch (_) {}
  }
}
