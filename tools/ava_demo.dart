import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:berik_dst/api.dart';
import 'package:berik_dst/look.dart';
import 'package:berik_dst/main.dart' as app;
import 'package:berik_dst/native.dart';
import 'package:berik_dst/screens/avatar.dart';
import 'package:berik_dst/widgets/glass_bar.dart';
import 'package:berik_dst/widgets/live/card.dart';
import 'package:berik_dst/widgets/ui.dart';
import 'package:flutter/material.dart';

/// Аватар мен фонды нағыз iOS-та тексеру (glass.yml: demo = ava). Программаның өзі, серверінің орнында осындағы жалған сервер.
/// Өзі басып жүреді, workflow әр 5 секунд сайын суретке түсіреді, қадамдардың уақыты app.log ішінде
Map<String, dynamic> _ava = {'kind': 'live', 'id': 'g_cat', 'hat': 'crown', 'mood': 'idle', 'bg': 'lamp', 'bgimg': '', 'img': ''};

Future<void> _server() async {
  final s = await HttpServer.bind('127.0.0.1', 8124);
  s.listen((r) async {
    final a = r.uri.queryParameters['a'];
    Object o = {'ok': true};
    if (a == 'me') {
      o = {
        'ok': true,
        'user': {'id': 1, 'name': 'Айгүл Серікова', 'phone': '7005550000', 'img': '', 'position': 'Курьер', 'ava': _ava},
        'company': {'name': 'Nevada', 'city': 'shymkent'}, 'sections': ['courier'], 'types': [], 'att': false, 'pay': true, 'queue': false, 'whatsapp': '', 'lang': 'kz',
      };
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
  GlassBar? bar;
  _walk((e) => e.widget is GlassBar ? bar = e.widget as GlassBar : null);
  bar?.onTap(bar!.items.length - 1);
  _log('Аккаунт, мәзір native=${GlassBar.native}');
  await w(16);
  _tap('Аватар мен фон');
  await w(16);
  _tap('Фон');
  await w(8);
  _tap('Аватар');
  _tap('Аватарсыз');
  await w(3);
  _tap('Елестер');
  await w(3);
  _tap('Сақтау');
  await w(14);
  await Look.i.set('dark');
  _log('қараңғы');
  await w(6);
  _tap('Аватар мен фон');
  await w(14);
  // Бұрынғы қатенің өзі: астындағы беттің WebView-і жабылмаған күйі, салыстыру үшін
  _log('ескіше: екі WebView');
  unawaited(app.navKey.currentState!.push(MaterialPageRoute<void>(builder: (c) => Scaffold(body: Column(children: [
        LiveCard(ava: const {'kind': 'live', 'id': 'g_cat', 'hat': 'crown', 'mood': 'idle', 'bg': 'lake', 'bgimg': '', 'img': ''}, name: 'А', height: 320, child: const Text('Ескі')),
        TextButton(onPressed: () => showSheet<Object?>(c, (_) => const AvatarSheet(ava: {'kind': 'live', 'id': 'g_dj', 'hat': 'none', 'mood': 'idle', 'bg': 'lake', 'bgimg': '', 'img': ''}, name: 'А', head: Text('Ескі терезе')), grab: false), child: const Text('Ескісін ашу')),
      ])))));
  await w(8);
  Element? b;
  _walk((e) => e.widget is TextButton ? b = e : null);
  (b?.widget as TextButton?)?.onPressed?.call();
  await w(16);
  _log('БІТТІ');
}
