import 'package:flutter/widgets.dart';

import 'view_io.dart' if (dart.library.js_interop) 'view_web.dart' as impl;

/// Аватар карточкасы салынатын шағын бет (assets/ava/card.html). Телефонда WebView, тексеретін web көшірмеде iframe
abstract class LiveView {
  Widget get widget;
  void js(String code);
  void dispose();

  static LiveView open(String html, ValueChanged<String> onMsg) => impl.open(html, onMsg);
}
