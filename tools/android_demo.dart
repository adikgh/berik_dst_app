import 'dart:convert';
import 'dart:io';

import 'package:berik_dst/screens/home.dart';
import 'package:berik_dst/screens/web_page.dart';
import 'package:berik_dst/api.dart';
import 'package:berik_dst/look.dart';
import 'package:berik_dst/main.dart' as app;
import 'package:berik_dst/native.dart';
import 'package:berik_dst/notify.dart';
import 'package:berik_dst/shift.dart';
import 'package:berik_dst/widgets/glass_bar.dart';
import 'package:flutter/material.dart';

/// Программаны Android эмуляторында тексеру (android_check.yml + android_check.sh): жұмысшы бетін тіркейді, «Келдім», жұмыс орнынан шығып
/// қайтады, «Кеттім»; сосын директордың беттері мен веб беттен файл таңдау. Серверінің орнында осындағы жалған сервер, сандары ойдан.
/// Журналда «ҚАДАМ» деп басталатын жолдар, скрипт соларды күтіп, саусақ пен локацияны өзі қозғайды
const _place = {'id': 5, 'name': 'Nevada', 'lat': 42.3417, 'lon': 69.5901, 'radius': 60};
bool _boss = false;
String _face = 'none';
int _in = 0;

Map<String, Object> _i(String k, String t, String i, [String s = '']) => {'k': k, 't': t, 'i': i, 's': s, 'n': 0};
final _web = {
  'an': [_i('dishes', 'Тағамдар', 'utensils'), _i('abc', 'ABC анализ', 'sort-amount-down'), null, _i('clients', 'Клиенттер', 'users')],
  'rep': [_i('kassa', 'Касса', 'cash-register'), _i('daily', 'Күндік есеп', 'book'), null, _i('opiu', 'ОПиУ', 'table'), _i('zp', 'Жалақы', 'wallet')],
  'add': [_i('exp', 'Расход', 'hand-holding-usd', 'Аренда, коммуналка, таргет'), _i('sh', 'Смена', 'calendar-check', 'Бүгін кім жұмыста'), _i('pay', 'Жалақы', 'wallet', 'Берілді · Бонус · Штраф'), _i('wb', 'Накладной', 'file-invoice', 'Жеткізушіден келген тауар')],
  'dish': [_i('menu', 'Мәзір', 'list-ul'), _i('stop', 'Стоп-лист', 'ban'), _i('cost', 'Себес', 'calculator')],
  'set': [_i('company', 'Компания баптаулары', 'cog'), _i('staff', 'Жұмысшылар', 'id-badge')],
};
final _pays = [
  {'name': 'Kaspi QR', 's': 180000, 'c': '#E5484D'},
  {'name': 'Қолма-қол', 's': 70000, 'c': '#0EA768'},
];
final _stat = {
  'ok': true, 'mode': 'd', 'from': '2026-12-23', 'to': '2026-12-23', 'cur': true, 'n': 50, 'sum': 250000, 'avg': 5000, 'off': 1, 'off_sum': 4000, 'kept': 0, 'per_day': 250000, 'delivery': 15000,
  'prev': {'n': 40, 'sum': 200000, 'avg': 5000, 'off': 2},
  'types': <Object>[], 'pays': _pays,
  'net': {'sales': 250000, 'cost': 100000, 'cost_p': 80000, 'net': 150000, 'pct': 60, 'filled': true, 'prev_sales': 200000, 'prev_net': 100000},
  'full': {
    'pays': _pays,
    'types': [{'id': 1, 'name': 'Жеткізу', 'n': 30, 's': 150000}, {'id': 2, 'name': 'Өзімен', 'n': 20, 's': 100000}],
    'series': [for (var h = 9; h < 24; h++) {'k': '$h', 'n': h ~/ 3, 's': (h % 5 + 2) * 5000, 'o': 0, 'on': h == 20, 'wk': false}],
    'trend': {'y1': 70, 'y2': 30, 'pct': 24},
    'top': [for (var i = 1; i < 6; i++) {'name': 'Тағам $i', 'n': 12 - i, 's': 60000 - i * 8000}],
    'wd': <Object>[], 'future': {'n': 0, 's': 0}, 'branch': 0, 'branches': <Object>[],
  },
};
Map<String, Object> _order(int n, String st, String color) => {
      'id': n, 'number': 'N$n', 'type': 1, 'type_name': 'Жеткізу', 'status': 1, 'status_name': st, 'status_color': color, 'time': '1$n:20', 'created': '2026-12-23 1$n:20:00', 'preorder': '',
      'courier_id': 0, 'courier_name': '', 'courier_can_change': true, 'can_give': false, 'can_table': false,
      'items': [{'name': 'Лағман', 'qty': 2, 'price': 1800, 'sum': 3600}, {'name': 'Айран', 'qty': 1, 'price': 400, 'sum': 400}],
      'delivery': 500, 'promo_name': '', 'promo_discount': 0, 'total': 4000, 'prepay': 0, 'prepay_method': '', 'pay_cash': 0, 'payment_method': '', 'refuse_reason': '', 'kept_sum': 0,
      'address': 'Тәуке хан даңғылы, 1$n', 'floor_apt': '2 қабат, 14', 'operator': 'Дана', 'phone': '700555000$n', 'rest': 4500,
    };

const _page = '<!doctype html><meta charset=utf-8><meta name=viewport content="width=device-width"><body style="font:18px sans-serif;padding:20px">'
    '<h3>Накладной</h3><input id=f type=file accept="image/*,.pdf" style="font-size:18px;display:block;height:80px;width:100%"><p id=o>файл жоқ</p>'
    '<script>f.onchange=()=>{const r=new FileReader();r.onload=()=>{o.textContent="файл: "+r.result.byteLength+" байт";fetch("/api/?a=web_file&n="+r.result.byteLength)};r.readAsArrayBuffer(f.files[0])}</script>';

void _log(String s) => debugPrint('ҚАДАМ $s');

Future<void> _server() async {
  final s = await HttpServer.bind('127.0.0.1', 8124);
  s.listen((r) async {
    final a = r.uri.queryParameters['a'];
    final body = await utf8.decoder.bind(r).join();
    final j = body.startsWith('{') ? jsonDecode(body) as Map : const {};
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (r.uri.path == '/page') {
      r.response.headers.contentType = ContentType.html;
      r.response.write(_page);
      await r.response.close();
      return;
    }
    Object o = {'ok': true};
    switch (a) {
      case 'me':
        o = {
          'ok': true,
          'user': {'id': 1, 'name': 'Айгүл Серікова', 'first': 'Айгүл', 'last': 'Серікова', 'phone': '7005550000', 'img': '', 'position': _boss ? 'Директор' : 'Раздача', 'ava': {'kind': 'live', 'id': 'g_cat', 'hat': 'crown', 'mood': 'idle', 'bg': 'lamp', 'bgimg': '', 'img': ''}},
          'company': {'id': 1, 'name': 'Nevada', 'city': 'shymkent'}, 'sections': _boss ? ['stat', 'team', 'orders'] : ['dist', 'tasks'], 'types': ['delivery', 'yourself', 'coffee'],
          'att': !_boss, 'pay': !_boss, 'queue': false, 'whatsapp': '', 'lang': 'kz', if (_boss) 'web': _web,
        };
      case 'stat':
        o = _stat;
      case 'att':
        o = {
          'ok': true, 'now': now, 'name': 'Айгүл', 'role': 'Раздача', 'start': '09:00', 'places': [_place], 'face': _face, 'days': <Object>[], 'tasks_left': 2, 'track': true, 'queue': false,
          'shift': _in == 0 ? null : {'id': 1, 'in': _in, 'out': 0, 'min': (now - _in) ~/ 60, 'miss': false, 'away': 0, 'away_n': 0, 'away_now': false, 'day': '2026-12-23', 'outs': <Object>[], 'why': <String, Object>{}},
        };
      case 'att_face':
        _log('СЕРВЕР att_face vec=${(j['vec'] as List).length} photo=${base64Decode(j['photo'] as String).length}');
        _face = 'ok';
        o = {'ok': true, 'face': 'ok'};
      case 'att_in' || 'att_out':
        final v = j['vec'] as List?;
        _log('СЕРВЕР $a vec=${v?.length} lat=${j['lat']} acc=${j['acc']} mock=${j['mock']}');
        if (v == null) {
          o = {'ok': false, 'error': 'face_bad'};
        } else {
          _in = a == 'att_in' ? now : 0;
          o = {'ok': true, 'at': now};
        }
      case 'att_ev':
        _log('СЕРВЕР оқиға ${[for (final e in j['events'] as List) '${e['k']} орны=${e['place']} ${now - (e['t'] as int)} с бұрын'].join('; ')}');
      case 'orders':
        o = {'ok': true, 'orders': [_order(1, 'Дайын', '#0EA768'), _order(2, 'Дайындалып жатыр', '#E8A23D')]};
      case 'poll':
        o = {'ok': true, 'last_id': _boss ? 0 : now ~/ 40, 'counts': {'new': _boss ? 0 : now ~/ 40 % 50}};
      case 'web':
        o = {'ok': true, 'url': 'http://127.0.0.1:8124/page'};
      case 'web_file':
        _log('СЕРВЕР файл ${r.uri.queryParameters['n']} байт');
      case 'all':
        o = {'ok': true, 'orders': [_order(1, 'Дайын', '#0EA768'), _order(2, 'Дайындалып жатыр', '#E8A23D')], 'types': <Object>[], 'open': 2, 'closed': 0, 'day': '2026-12-23', 'today': '2026-12-23', 'total': 2};
      case 'couriers':
        o = {'ok': true, 'couriers': <Object>[]};
    }
    r.response.headers.contentType = ContentType.json;
    r.response.write(jsonEncode(o));
    await r.response.close();
  });
}

void _walk(void Function(Element e) f) {
  void go(Element e) {
    f(e);
    e.visitChildren(go);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(go);
}

bool _tap(String s) {
  Element? hit;
  _walk((e) => (e.widget is Text && (e.widget as Text).data == s) ? hit = e : null);
  VoidCallback? cb;
  hit?.visitAncestorElements((e) {
    final w = e.widget;
    cb = w is InkWell ? w.onTap : (w is GestureDetector ? w.onTap : null);
    return cb == null;
  });
  cb?.call();
  if (cb != null) _log('басылды «$s»');
  return cb != null;
}

Future<void> _w(int s) => Future<void>.delayed(Duration(seconds: s));

Future<void> _until(String what, bool Function() f, [int max = 120]) async {
  for (var i = 0; i < max * 2; i++) {
    if (f()) return;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  _log('ҚАТЕ күткен нәрсе болмады: $what');
}

GlassBar _bar() {
  GlassBar? b;
  _walk((e) => e.widget is GlassBar ? b = e.widget as GlassBar : null);
  return b!;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final old = FlutterError.onError;
  FlutterError.onError = (d) {
    _log('ҚАТЕ Flutter: ${d.exceptionAsString().split('\n').first}');
    old?.call(d);
  };
  await _server();
  Api.i.token = 'demo';
  Api.i.lang = 'kz';
  await Look.i.set('light');
  await Notifier.i.init();
  runApp(const app.DstApp());
  await _until('смена күйі', () => Shift.i.d != null);
  await _w(5);
  _log('БАСТАУ-1 supported=${Native.supported}');
  await _until('келісім терезесі', () => _has('Келісемін'));
  await _w(1);
  _log('келісім терезесі ашық');
  await _w(4);
  _tap('Келісемін');
  await _until('бет тіркелді', () => _face == 'ok');
  await _w(6);
  _log('БАСТАУ-2');
  await _until('смена ашылды', () => _in > 0);
  await _w(3);
  _log('батарея терезесі');
  await _w(3);
  _tap('Кейін');
  await _w(4);
  _log('ЖҰМЫСТА always=${Shift.i.always} precise=${Shift.i.precise}');
  // Скрипт локацияны алысқа, сосын кері жылжытады. Смена бітті деген белгі: локация өшіріліп-қосылған соңғы оқиға
  await _until('скрипт бітті', () => _done, 900);
  _log('ҚАЙТА АШЫЛДЫ');
  _bar().onTap(_bar().items.length - 1);
  await _w(6);
  _log('жұмысшының Аккаунты');
  await _w(20);
  _log('аватар');
  await _w(3);
  _boss = true;
  _in = 0;
  Shift.i.stop();
  await Native.clear();
  app.navKey.currentState!.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => HomeScreen(key: UniqueKey())), (_) => false);
  await _w(8);
  _log('Директор: Статистика');
  await _w(5);
  await _until('директор мәзірі', () => _bar().onPlus != null, 20);
  _bar().onPlus!();
  await _w(3);
  _log('Директор: «+»');
  await _w(3);
  _tap('Накладной');
  await _w(8);
  _log('ВЕБ БЕТ');
  await _until('веб бет жабылды', () => !_webOpen(), 90);
  await Look.i.set('dark');
  await _w(3);
  _bar().onTap(2);
  await _w(3);
  _log('қараңғы');
  await _w(4);
  _log('БІТТІ');
  await _until('камера белгісі', () => File('/data/data/kz.berikpos.berik_dst/files/camera').existsSync(), 30);
  try {
    _log('КАМЕРА ${await Native.face(enroll: false, lang: 'ru')}');
  } catch (e) {
    _log('КАМЕРА ҚАТЕ $e');
  }
}

bool _webOpen() {
  var y = false;
  _walk((e) => e.widget is WebScreen ? y = true : null);
  return y;
}

bool _has(String s) {
  var y = false;
  _walk((e) => e.widget is Text && (e.widget as Text).data == s ? y = true : null);
  return y;
}

/// Скрипт программаны фоннан қайта ашқанда (файл арқылы белгі береді)
bool get _done => File('/data/data/kz.berikpos.berik_dst/files/go').existsSync();
