import 'dart:convert';
import 'dart:io';

import 'package:berik_dst/api.dart';
import 'package:berik_dst/look.dart';
import 'package:berik_dst/main.dart' as app;
import 'package:berik_dst/native.dart';
import 'package:berik_dst/widgets/glass_bar.dart';
import 'package:flutter/material.dart';

/// Директордың программасын нағыз iOS-та тексеру (glass.yml: demo = ava): Статистика, «+», веб бет, Отчет, Аккаунт, аватар терезесі.
/// Программаның өзі, серверінің орнында осындағы жалған сервер (сандары да ойдан).
/// Өзі басып жүреді, workflow әр 5 секунд сайын суретке түсіреді, қадамдардың уақыты app.log ішінде
Map<String, dynamic> _ava = {'kind': 'live', 'id': 'g_cat', 'hat': 'crown', 'mood': 'idle', 'bg': 'lamp', 'bgimg': '', 'img': ''};

Map<String, Object> _i(String k, String t, String i, [String s = '', int n = 0]) => {'k': k, 't': t, 'i': i, 's': s, 'n': n};

final _web = {
  'an': [_i('dishes', 'Тағамдар', 'utensils'), _i('an_comp', 'Құрамы', 'layer-group'), _i('abc', 'ABC анализ', 'sort-amount-down'), null, _i('clients', 'Клиенттер', 'users'), _i('operator', 'Оператор', 'user-headset')],
  'rep': [_i('kassa', 'Касса', 'cash-register'), _i('daily', 'Күндік есеп', 'book'), null, _i('opiu', 'ОПиУ', 'table'), _i('rnp', 'РНП', 'heartbeat'), _i('zp', 'Жалақы', 'wallet')],
  'add': [_i('exp', 'Расход', 'hand-holding-usd', 'Аренда, коммуналка, таргет'), _i('sh', 'Смена', 'calendar-check', 'Бүгін кім жұмыста'), _i('pay', 'Жалақы', 'wallet', 'Берілді · Бонус · Штраф'), _i('wb', 'Накладной', 'file-invoice', 'Жеткізушіден келген тауар')],
  'dish': [_i('menu', 'Мәзір', 'list-ul'), _i('catalog', 'Каталог', 'folder'), _i('stop', 'Стоп-лист', 'ban'), _i('comp', 'Құрамы', 'layer-group'), _i('raw', 'Шикізат (тауар)', 'box'), _i('waybill', 'Закуп', 'shopping-basket', '', 48), _i('cost', 'Себес', 'calculator', '', 29), _i('qr', 'QR меню', 'qrcode'), _i('promo', 'Акциялар', 'tags')],
  'set': [_i('start', 'Жұмысты бастау', 'rocket'), _i('company', 'Компания баптаулары', 'cog'), _i('staff', 'Жұмысшылар', 'id-badge')],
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

Future<void> _server() async {
  final s = await HttpServer.bind('127.0.0.1', 8124);
  s.listen((r) async {
    final a = r.uri.queryParameters['a'];
    Object o = {'ok': true};
    if (a == 'me') {
      o = {
        'ok': true,
        'user': {'id': 1, 'name': 'Айгүл Серікова', 'first': 'Айгүл', 'last': 'Серікова', 'phone': '7005550000', 'img': '', 'position': 'Директор', 'ava': _ava},
        'company': {'name': 'Nevada', 'city': 'shymkent'}, 'sections': ['stat', 'team', 'orders'], 'types': [], 'att': false, 'pay': false, 'queue': false, 'whatsapp': '', 'lang': 'kz', 'web': _web,
      };
    } else if (a == 'stat') {
      o = _stat;
    } else if (a == 'web') {
      o = {'ok': true, 'url': 'https://dstb.gprog.kz/'};
    } else if (a == 'avatar') {
      final body = await r.fold<List<int>>([], (l, x) => l..addAll(x));
      final t = latin1.decode(body);
      String f(String k) => RegExp('name="$k"\\r\\n\\r\\n([^\\r]*)').firstMatch(t)?.group(1) ?? '';
      _ava = {for (final k in const ['kind', 'id', 'hat', 'mood', 'bg']) k: f(k), 'bgimg': '', 'img': ''};
      _log('САҚТАУ ${body.length} байт $_ava');
      o = {'ok': true, 'ava': _ava};
    }
    r.response.headers.contentType = ContentType.json;
    r.response.write(jsonEncode(o));
    await r.response.close();
  });
}

void _log(String s) => debugPrint('ҚАДАМ ${DateTime.now().toIso8601String().substring(11, 19)} $s');

void _walk(void Function(Element e) f) {
  void go(Element e) {
    f(e);
    e.visitChildren(go);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(go);
}

/// Экрандағы жазуы бойынша басу (соңғы табылғаны: ең үстіңгісі)
void _tap(String s) {
  Element? hit;
  _walk((e) => (e.widget is Text && (e.widget as Text).data == s) ? hit = e : null);
  VoidCallback? cb;
  hit?.visitAncestorElements((e) {
    final w = e.widget;
    cb = w is InkWell ? w.onTap : (w is GestureDetector ? w.onTap : null);
    return cb == null;
  });
  _log('басу «$s» ${cb == null ? 'ТАБЫЛМАДЫ' : ''}');
  cb?.call();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _server();
  Api.i.token = 'demo';
  Api.i.lang = 'kz';
  await Look.i.set('light');
  GlassBar.native = await Native.glass();
  runApp(const app.DstApp());
  Future<void> w(int s) => Future<void>.delayed(Duration(seconds: s));
  await w(8);
  GlassBar bar() {
    GlassBar? b;
    _walk((e) => e.widget is GlassBar ? b = e.widget as GlassBar : null);
    return b!;
  }

  _log('Статистика, мәзір native=${GlassBar.native}');
  await w(12);
  bar().onTap(2);
  _log('Отчет');
  await w(12);
  bar().onTap(3);
  _log('Аккаунт');
  await w(25);
  _tap('Жеке деректер');
  await w(20);
  _tap('Фон');
  await w(12);
  app.navKey.currentState!.pop();
  await w(8);
  bar().onPlus!();
  _log('«+»: алғашқы WebView (аватар) симуляторды қатырады, сондықтан веб бет одан кейін');
  await w(10);
  _tap('Расход');
  await w(110);
  app.navKey.currentState!.pop();
  await w(10);
  await Look.i.set('dark');
  _log('қараңғы');
  await w(12);
  _log('БІТТІ');
}
