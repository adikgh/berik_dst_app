import 'package:flutter/widgets.dart';

import 'files.dart';
import 'page_io.dart' if (dart.library.js_interop) 'page_web.dart' as impl;

/// Веб админнің беті программа ішінде. Телефонда WebView, тексеретін web көшірмеде iframe
abstract class WebPage {
  Widget get widget;

  /// Беттің ішінде бір қадам артқа. false болса артында ештеңе жоқ
  Future<bool> back();
  void reload();
  void dispose();

  /// Беттегі микрофон батырмасы шықсын ба (Расходты айтып жазу). Android-та рұқсат сұрауы жоқ, әзірге тек iPhone
  static bool get mic => impl.mic;

  /// onReady: бет көрінетін болды; onMsg: беттен келген белгі (app_add.php → Port); onFail: ашылмады;
  /// onAsk: беттің confirm / alert терезесі, программаның өз терезесімен; onFile: беттегі файл өрісі (тек Android)
  static WebPage open(
    String url, {
    required Color bg,
    required VoidCallback onReady,
    required VoidCallback onFail,
    required ValueChanged<String> onMsg,
    required Future<bool> Function(String text, bool confirm) onAsk,
    required Future<List<String>> Function(FileAsk ask) onFile,
  }) =>
      impl.open(url, bg: bg, onReady: onReady, onFail: onFail, onMsg: onMsg, onAsk: onAsk, onFile: onFile);

  /// Аккаунттан шыққанда: келесі адам алдыңғының админін көрмесін
  static Future<void> forget() => impl.forget();
}
