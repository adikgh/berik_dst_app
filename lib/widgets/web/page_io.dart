import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'files.dart';
import 'page.dart';

bool get mic => defaultTargetPlatform == TargetPlatform.iOS;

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
  required Future<List<String>> Function(FileAsk ask) onFile,
}) =>
    _Io(url, bg, onReady, onFail, onMsg, onAsk, onFile);

class _Io implements WebPage {
  // Бет тек өз сайтымыз (onNavigationRequest), сондықтан микрофонды беттің өзі қайта сұрамайды, жүйенің бір рұқсаты жетеді
  final _c = WebViewController(
    onPermissionRequest: (r) => unawaited(mic && r.types.every((t) => t == WebViewPermissionResourceType.microphone) ? r.grant() : r.deny()),
  );
  final String _host;
  bool _off = false, _seen = false;
  Timer? _look;

  _Io(String url, Color bg, VoidCallback onReady, VoidCallback onFail, ValueChanged<String> onMsg, Future<bool> Function(String, bool) onAsk, Future<List<String>> Function(FileAsk) onFile) : _host = Uri.parse(url).host {
    unawaited(_start(url, bg, onReady, onFail, onMsg, onAsk, onFile));
  }

  Future<void> _start(String url, Color bg, VoidCallback onReady, VoidCallback onFail, ValueChanged<String> onMsg, Future<bool> Function(String, bool) onAsk, Future<List<String>> Function(FileAsk) onFile) async {
    try {
      final a = _c.platform;
      if (a is AndroidWebViewController) await _android(a, onFile);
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
        onPageStarted: (_) => _watch(onReady),
        onPageFinished: (_) => _show(onReady),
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

  /// Android WebView-де файл таңдау мен «қай жердемін» өздігінен істемейді
  Future<void> _android(AndroidWebViewController a, Future<List<String>> Function(FileAsk) onFile) async {
    await a.setOnShowFileSelector((p) async {
      if (_off) return const [];
      try {
        return await onFile(FileAsk(p.acceptTypes, camera: p.isCaptureEnabled, many: p.mode == FileSelectorMode.openMultiple));
      } catch (_) {
        return const []; // бос жауап келмесе, беттің файл өрісі қайта ашылмай қалады
      }
    });
    await a.setGeolocationPermissionsPromptCallbacks(
        onShowPrompt: (r) async => GeolocationPermissionsResponse(allow: Uri.tryParse(r.origin)?.host == _host, retain: false));
  }

  /// onPageFinished соңғы суретке (сыртқы картаға, қаріпке) дейін күтеді, ал бет одан көп бұрын дайын болады:
  /// мазмұны шыққан бойда көрсетеміз
  void _watch(VoidCallback onReady) {
    _look?.cancel();
    if (_seen || _off) return;
    _look = Timer.periodic(const Duration(milliseconds: 300), (_) async {
      try {
        final s = await _c.runJavaScriptReturningResult("document.readyState != 'loading' && location.protocol != 'about:' ? 1 : 0");
        if ('$s' == '1' || '$s' == '1.0') _show(onReady);
      } catch (_) {}
    });
  }

  void _show(VoidCallback onReady) {
    _look?.cancel();
    if (_off || _seen) return;
    _seen = true;
    onReady();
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
    _look?.cancel();
    unawaited(_c.loadHtmlString('').catchError((_) {}));
  }
}
