import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'view.dart';

/// Тек браузердегі тексеру көшірмесі үшін
LiveView open(String html, ValueChanged<String> onMsg) => _Web(html, onMsg);

class _Web implements LiveView {
  static int _n = 0;
  final String _id = 'ava${_n++}';
  final _f = web.document.createElement('iframe') as web.HTMLIFrameElement;
  late final JSFunction _on;

  _Web(String html, ValueChanged<String> onMsg) {
    _f.setAttribute('srcdoc', html.replaceFirst('<head>', '<head><script>window.AVID="$_id"</script>'));
    _f.setAttribute('style', 'border:0;width:100%;height:100%;background:transparent;pointer-events:none');
    _on = ((web.MessageEvent e) {
      final d = e.data;
      if (d == null || !d.isA<JSObject>()) return;
      final o = d as JSObject;
      if (o.getProperty('ava'.toJS).dartify() == _id) onMsg('${o.getProperty('s'.toJS).dartify()}');
    }).toJS;
    web.window.addEventListener('message', _on);
    ui_web.platformViewRegistry.registerViewFactory(_id, (int _) => _f);
  }

  @override
  late final Widget widget = HtmlElementView(viewType: _id);

  @override
  void js(String code) => (_f.contentWindow as JSObject?)?.callMethod('eval'.toJS, code.toJS);

  @override
  void dispose() => web.window.removeEventListener('message', _on);
}
