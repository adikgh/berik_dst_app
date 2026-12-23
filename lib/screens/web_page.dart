import 'dart:convert';

import 'package:flutter/material.dart';

import '../api.dart';
import '../look.dart';
import '../native.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/ui.dart';
import '../widgets/web/files.dart';
import '../widgets/web/page.dart';

/// Программада әлі жоқ бөлім: веб админнің өз беті программаның ішінде ашылады (сервер: a=web, config/app_web.php).
/// Атауы мен артқа батырмасы программанікі
class WebScreen extends StatefulWidget {
  final String keyName, title;

  /// «+» терезесі: астынан шығады, бұрышында «×»
  final bool add;
  const WebScreen({super.key, required this.keyName, required this.title, this.add = false});

  static Future<void> open(BuildContext context, String key, String title, {bool add = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(fullscreenDialog: add, builder: (_) => WebScreen(keyName: key, title: title, add: add)));

  @override
  State<WebScreen> createState() => _WebScreenState();
}

class _WebScreenState extends State<WebScreen> {
  WebPage? _p;
  bool _ready = false, _leave = false;
  Object? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _p?.dispose();
    setState(() {
      _p = null;
      _err = null;
      _ready = false;
    });
    try {
      final d = await Api.i.post('web', {'key': widget.keyName, 'look': Look.i.dark ? 'dark' : 'light', if (WebPage.mic) 'mic': '1'});
      if (!mounted) return;
      setState(() => _p = WebPage.open('${d['url']}', bg: _bg, onReady: _on, onFail: _fail, onMsg: _msg, onAsk: _ask, onFile: (a) async => mounted ? pickFiles(context, a) : const []));
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  Color get _bg => widget.add ? kCard : kBg;

  void _on() {
    if (mounted && !_ready) setState(() => _ready = true);
  }

  void _fail() {
    // Ашылып тұрған беттің бір бөлігі жүктелмей қалса, бетті жаппаймыз
    if (mounted && !_ready) setState(() => _err = ApiError('network'));
  }

  /// app_add.php: іс бітті (сақталды), бет жабылады
  void _msg(String m) {
    if (!mounted) return;
    Object? d;
    try {
      d = jsonDecode(m);
    } catch (_) {
      return;
    }
    if (d is! Map || d['close'] != 1) return;
    final s = '${d['msg'] ?? ''}'.trim(), bar = ScaffoldMessenger.of(context);
    _close();
    if (s.isNotEmpty) bar.showSnackBar(SnackBar(content: Text(s)));
  }

  Future<bool> _ask(String text, bool confirm) async {
    if (!mounted) return false;
    if (confirm) return askSheet(context, title: text, ok: tw('Иә', 'Да', 'Yes', 'Ha', 'Ооба'), no: tw('Жоқ', 'Нет', 'No', 'Yo‘q', 'Жок'));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    return true;
  }

  void _close() {
    if (_leave || !mounted) return;
    setState(() => _leave = true);
    if (!Native.android) return Navigator.of(context).pop();
    // PopScope-тың canPop-ы жаңарып үлгерсін
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  /// Беттің ішінде тереңдеп кеткен болса, алдымен сол бір қадам артқа қайтады
  Future<void> _back() async {
    if (_err == null && !widget.add && await (_p?.back() ?? Future.value(false))) return;
    _close();
  }

  @override
  void dispose() {
    _p?.dispose();
    super.dispose();
  }

  /// Android-тың артқа қимылы да беттің ішімен қайтады. iPhone-да шетінен сырғыту бұрынғыдай жұмыс істейді
  @override
  Widget build(BuildContext context) => Native.android ? PopScope(canPop: _leave, onPopInvokedWithResult: (done, _) => done ? null : _back(), child: _page()) : _page();

  Widget _page() => Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _bg,
          surfaceTintColor: _bg,
          titleSpacing: 0,
          leadingWidth: 60,
          leading: Center(child: IconBtn(widget.add ? Far.times : Far.chevronLeft, widget.add ? tw('Жабу', 'Закрыть', 'Close', 'Yopish', 'Жабуу') : tw('Артқа', 'Назад', 'Back', 'Orqaga', 'Артка'), widget.add ? _close : _back, size: 40)),
          title: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.title, style: const TextStyle(fontSize: 22))),
        ),
        body: Stack(fit: StackFit.expand, children: [
          if (_p != null) _p!.widget,
          IgnorePointer(
            ignoring: _ready,
            child: AnimatedOpacity(
              opacity: _ready ? 0 : 1,
              duration: const Duration(milliseconds: 260),
              child: ColoredBox(
                color: _bg,
                child: Center(
                  child: _err == null
                      ? const CircularProgressIndicator()
                      : Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(errText(_err!)),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: _load, child: Text(tw('Қайталау', 'Повторить', 'Retry', 'Qaytarish', 'Кайталоо'))),
                        ]),
                ),
              ),
            ),
          ),
        ]),
      );
}
