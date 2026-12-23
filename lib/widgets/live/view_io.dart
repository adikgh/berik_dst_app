import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'view.dart';

LiveView open(String html, ValueChanged<String> onMsg) => _Io(html, onMsg);

class _Io implements LiveView {
  final String html;
  late final WebViewController _c;
  bool _off = false;

  _Io(this.html, ValueChanged<String> onMsg) {
    _c = WebViewController();
    unawaited(_start(onMsg));
  }

  Future<void> _start(ValueChanged<String> onMsg) async {
    try {
      await _c.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _c.setBackgroundColor(const Color(0x00000000));
      await _c.addJavaScriptChannel('Port', onMessageReceived: (m) => _off ? null : onMsg(m.message));
      await _c.setNavigationDelegate(NavigationDelegate(
        // Жад жетпегенде iOS беттің процесін жабады: қайта ашамыз
        onWebResourceError: (e) {
          if (!_off && e.errorType == WebResourceErrorType.webContentProcessTerminated) unawaited(_c.loadHtmlString(html));
        },
      ));
      await _c.loadHtmlString(html);
    } catch (_) {} // ашылмаса, орнындағы қозғалмайтын сурет қалады
  }

  @override
  late final Widget widget = WebViewWidget(controller: _c);

  @override
  void js(String code) => unawaited(_c.runJavaScript(code).catchError((_) {}));

  @override
  void dispose() {
    _off = true;
    unawaited(_c.loadHtmlString('').catchError((_) {}));
  }
}
