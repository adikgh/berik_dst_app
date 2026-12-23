import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'files.dart';
import 'page.dart';

/// Тек браузердегі тексеру көшірмесі үшін
Future<void> forget() async {}

bool get mic => false;

WebPage open(
  String url, {
  required Color bg,
  required VoidCallback onReady,
  required VoidCallback onFail,
  required ValueChanged<String> onMsg,
  required Future<bool> Function(String text, bool confirm) onAsk,
  required Future<List<String>> Function(FileAsk ask) onFile,
}) =>
    _Web(url, onReady);

class _Web implements WebPage {
  static int _n = 0;
  final String _id = 'page${_n++}';

  _Web(String url, VoidCallback onReady) {
    final f = web.document.createElement('iframe') as web.HTMLIFrameElement;
    f.setAttribute('style', 'border:0;width:100%;height:100%');
    f.setAttribute('src', url);
    ui_web.platformViewRegistry.registerViewFactory(_id, (int _) => f);
    Future<void>.delayed(const Duration(seconds: 1), onReady);
  }

  @override
  late final Widget widget = HtmlElementView(viewType: _id);

  @override
  Future<bool> back() async => false;

  @override
  void reload() {}

  @override
  void dispose() {}
}
