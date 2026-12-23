import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'native.dart';

/// Сервер мекенжайы. Жинағанда өзгертуге болады:
/// flutter build apk --dart-define=API_URL=https://example.kz
const String kDefaultServer = String.fromEnvironment('API_URL', defaultValue: 'https://dstb.gprog.kz');

class ApiError implements Exception {
  final String code;
  final int status;

  /// Сервердің толық жауабы (мысалы far қатесінде: place, dist, radius)
  final Map<String, dynamic> data;
  ApiError(this.code, [this.status = 0, this.data = const {}]);
  bool get isAuth => status == 401 || code == 'auth';
  @override
  String toString() => code;
}

/// Сервердің /api/ сұраулары (berik_adm: api/index.php, api/att.php)
class Api {
  Api._();
  static final Api i = Api._();

  final String server = kDefaultServer;
  String? token;
  String lang = 'kz';

  /// Компания қаласы (2GIS сілтемесі үшін), a=me-ден келеді
  String city = 'shymkent';

  /// Смена ашық па («Жұмыс» беті жаңартып тұрады). Ашық кезде аккаунттан шығуға болмайды
  final onShift = ValueNotifier<bool>(false);

  /// Токен жарамсыз болса шақырылады (кіру бетіне қайтару үшін)
  void Function()? onLogout;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('server'); // ескі нұсқадағы қолмен жазылған мекенжай
    token = p.getString('token');
    lang = p.getString('lang') ?? 'kz';
    if (!const ['kz', 'en', 'uz', 'ky', 'ru'].contains(lang)) lang = 'kz';
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('lang', lang);
    if (token == null) {
      await p.remove('token');
    } else {
      await p.setString('token', token!);
    }
  }

  Future<void> setLang(String l) async {
    lang = l;
    await _save();
  }

  Future<void> logout() async {
    token = null;
    onShift.value = false;
    await Native.clear();
    await _save();
  }

  Uri _uri(String a, [Map<String, String>? q]) =>
      Uri.parse('$server/api/').replace(queryParameters: {'a': a, ...?q});

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-Lang': lang,
        if (token != null) 'Authorization': 'Bearer $token',
        if (token != null) 'X-Token': token!,
      };

  Future<Map<String, dynamic>> _handle(http.Response r) async {
    Map<String, dynamic> d;
    try {
      d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiError('server', r.statusCode);
    }
    if (d['ok'] != true) {
      final e = ApiError('${d['error'] ?? 'error'}', r.statusCode, d);
      if (e.isAuth && token != null) {
        await logout();
        onLogout?.call();
      }
      throw e;
    }
    return d;
  }

  Future<Map<String, dynamic>> get(String a, [Map<String, String>? q]) async {
    try {
      final r = await http.get(_uri(a, q), headers: _headers).timeout(const Duration(seconds: 20));
      return await _handle(r);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError('network');
    }
  }

  Future<Map<String, dynamic>> post(String a, Map<String, dynamic> body) async {
    try {
      final r = await http
          .post(_uri(a), headers: _headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 20));
      return await _handle(r);
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError('network');
    }
  }

  /// Файлмен жіберу (аватар мен фон)
  Future<Map<String, dynamic>> upload(String a, Map<String, String> fields, Map<String, List<int>> files) async {
    try {
      final q = http.MultipartRequest('POST', _uri(a))
        ..headers.addAll({..._headers}..remove('Content-Type'))
        ..fields.addAll(fields)
        ..files.addAll([for (final f in files.entries) http.MultipartFile.fromBytes(f.key, f.value, filename: '${f.key}.jpg')]);
      return await _handle(await http.Response.fromStream(await q.send().timeout(const Duration(seconds: 60))));
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError('network');
    }
  }

  Future<void> login(String phone, String password) async {
    final d = await post('login', {'phone': phone, 'password': password});
    token = d['token'] as String;
    await _save();
  }

  Future<void> changePassword(String p) async {
    final d = await post('password', {'password': p});
    token = d['token'] as String;
    await _save();
  }

  String img(String path) => path.isEmpty ? '' : '$server$path';
}
