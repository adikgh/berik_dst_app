import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'page.dart';

Future<void> forget() async {
  try {
    await WebViewCookieManager().clearCookies();
  } catch (_) {}
}

WebPage open(
  String url, {
  required Color bg,
  required VoidCallback onReady,
  required VoidCallback onFail,
  required ValueChanged<String> onMsg,
  required Future<bool> Function(String text, bool confirm) onAsk,
}) =>
    _Io(url, bg, onReady, onFail, onMsg, onAsk);

class _Io implements WebPage {
  final _c = WebViewController();
  final String _host;
  bool _off = false;

  _Io(String url, Color bg, VoidCallback onReady, VoidCallback onFail, ValueChanged<String> onMsg, Future<bool> Function(String, bool) onAsk) : _host = Uri.parse(url).host {
    unawaited(_start(url, bg, onReady, onFail, onMsg, onAsk));
  }

  Future<void> _start(String url, Color bg, VoidCallback onReady, VoidCallback onFail, ValueChanged<String> onMsg, Future<bool> Function(String, bool) onAsk) async {
    try {
      await _c.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _c.setBackgroundColor(bg);
      await _c.addJavaScriptChannel('Port', onMessageReceived: (m) => _off ? null : onMsg(m.message));
      await _c.setOnJavaScriptAlertDialog((r) async => _off ? null : unawaited(onAsk(r.message, false)));
      await _c.setOnJavaScriptConfirmDialog((r) async => _off ? false : onAsk(r.message, true));
      await _c.setNavigationDelegate(NavigationDelegate(
        // Тек өз сайтымыз ішінде қалады: басқа сайт, қоңырау, WhatsApp телефонның өзінде ашылады
        onNavigationRequest: (r) async {
          final u = Uri.tryParse(r.url);
          if (u == null) return NavigationDecision.prevent;
          if (!r.isMainFrame || u.host == _host || const ['about', 'blob', 'data'].contains(u.scheme)) return NavigationDecision.navigate;
          unawaited(launchUrl(u, mode: LaunchMode.externalApplication).catchError((_) => false));
          return NavigationDecision.prevent;
        },
        onPageFinished: (_) => _off ? null : onReady(),
        onWebResourceError: (e) {
          if (_off) return;
          if (e.errorType == WebResourceErrorType.webContentProcessTerminated) return unawaited(_c.reload());
          // -999: бет өзі басқа бетке ауысып кетті
          if (e.isForMainFrame != false && e.errorCode != -999) onFail();
        },
        onHttpError: (e) => _off || e.request?.uri.path != '/get.php' ? null : onFail(),
      ));
      await _c.loadRequest(Uri.parse(url));
    } catch (_) {
      if (!_off) onFail();
    }
  }

  @override
  late final Widget widget = WebViewWidget(controller: _c);

  @override
  Future<bool> back() async {
    try {
      if (!await _c.canGoBack()) return false;
      await _c.goBack();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void reload() => unawaited(_c.reload().catchError((_) {}));

  @override
  void dispose() {
    _off = true;
    unawaited(_c.loadHtmlString('').catchError((_) {}));
  }
}
