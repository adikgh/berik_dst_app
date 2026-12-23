import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../api.dart';
import '../ui.dart';
import 'data.dart';
import 'view.dart';

/// Таңдау: kind (none, photo, live, look, film), id, hat, mood, bg ('' не own не кілт), bgimg, img. Серверден a=me ішінде келеді
typedef Ava = Map<String, dynamic>;

/// Карточкаға сырттан сұрау салу: батырма суреттері мен тізімге арналған қозғалмайтын сурет
class LiveCtl {
  _LiveCardState? _s;
  void poke() => _s?._view?.js('A.poke()');

  /// Терезе ашылғанда астындағы бет WebView-ін жабады. Әйтпесе iOS-та терезенің ортасы аппақ болады: Flutter астындағы
  /// екі native көріністің (осы карточка мен шыны мәзір) арасын бір қабатқа біріктіреді де, терезенің ақ түсі өз мазмұнын жауып қалады
  void sleep(bool v) => _s?._sleep(v);

  Future<Map<String, dynamic>?> _ask(String key, String code) async {
    final s = _s;
    if (s == null || !await s._ready.future.timeout(const Duration(seconds: 12), onTimeout: () => false) || s._view == null) return null;
    final c = s._wait[key] = Completer<Map<String, dynamic>?>();
    s._view!.js(code);
    return c.future.timeout(const Duration(seconds: 12), onTimeout: () => null);
  }

  /// Бас киім мен көңіл күйі дәл осы кейіпкердің өзінде: (бас киімдер, көңіл күйлері)
  Future<(List<Uint8List>, List<Uint8List>)?> tiles(String id, String hat) async {
    final r = await _ask('tiles', 'A.tiles(${jsonEncode(id)},${jsonEncode(hat)},${jsonEncode(avaHats(id))},${jsonEncode(avaMoods(id, hat))})');
    if (r == null || r['tiles'] != '$id|$hat') return null;
    List<Uint8List> l(Object? v) => [for (final s in v as List) base64Decode('$s')];
    return (l(r['hats']), l(r['moods']));
  }

  Future<Uint8List?> still() async {
    final s = '${(await _ask('still', 'A.still()'))?['still'] ?? ''}';
    return s.isEmpty ? null : base64Decode(s);
  }
}

/// Тірі аватар мен оның артындағы қозғалатын фон. Фон төменде картаның өз түсіне сіңеді.
/// Дайын болғанша орнында сол фон мен аватардың қозғалмайтын суреті тұрады
class LiveCard extends StatefulWidget {
  final Ava ava;
  final String name;
  final double height;
  final LiveCtl? ctl;

  /// Аватар орнының оң жағындағы жазу
  final Widget child;

  /// Аватар шеңбері: өлшемі мен астынан биіктігі. «Аккаунт» бетінде 60, таңдау терезесінде 104 (вебтегідей)
  final double size, bottom;

  /// Жазудың оң жағындағы бос орын
  final double right;
  const LiveCard({super.key, required this.ava, required this.name, required this.height, required this.child, this.ctl, this.size = full, this.bottom = 14, this.right = 14});

  /// Сол жақтан және беттегі толық өлшемі (card.html .avx)
  static const left = 16.0, full = 104.0;

  static bool alive(Ava a) => const ['live', 'look', 'film'].contains(a['kind']) || '${a['bg']}' != '';

  @override
  State<LiveCard> createState() => _LiveCardState();
}

class _LiveCardState extends State<LiveCard> {
  static Future<String>? _html;
  static final _films = <String, Future<String>>{};

  LiveView? _view;
  bool _opening = false, _on = false, _shown = false, _asleep = false;
  Completer<bool> _ready = Completer();
  final _wait = <String, Completer<Map<String, dynamic>?>>{};

  static Future<String> _b64(String f) async => 'data:image/webp;base64,${base64Encode((await rootBundle.load('assets/ava/$f.webp')).buffer.asUint8List())}';

  /// Бет те, суреттер де программаның ішінде: интернет керек емес
  static Future<String> _page() async {
    final t = await Future.wait([for (final f in const ['card.html', 'live.js', 'bg.js', 'card.js']) rootBundle.loadString('assets/ava/$f', cache: false)]);
    final p = await Future.wait([for (final f in const ['cars', 'zoo5', 'film']) _b64(f)]);
    return '${t[0]}<script>window.AV={cars:"${p[0]}",zoo5:"${p[1]}",film:"${p[2]}"};</script><script>${t[1]}</script><script>${t[2]}</script><script>${t[3]}</script>';
  }

  Future<String> _json() async {
    final a = widget.ava;
    String url(Object? v) => '$v'.startsWith('data:') ? '$v' : Api.i.img('${v ?? ''}');
    final id = '${a['id']}';
    final n = widget.name.trim();
    return jsonEncode({
      for (final k in const ['kind', 'id', 'hat', 'mood', 'bg']) k: a[k],
      'img': url(a['img']),
      'bgimg': url(a['bgimg']),
      'ini': n.isEmpty ? '' : n.substring(0, 1).toUpperCase(),
      if (a['kind'] == 'film') 'film': await (_films[id] ??= _b64(id)),
    }).replaceAll('</', r'<\/');
  }

  @override
  void initState() {
    super.initState();
    widget.ctl?._s = this;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Бет көрінбей тұрғанда анимация тоқтайды
    _on = TickerMode.valuesOf(context).enabled && (ModalRoute.of(context)?.isCurrent ?? true);
    _sync();
  }

  @override
  void didUpdateWidget(LiveCard o) {
    super.didUpdateWidget(o);
    widget.ctl?._s = this;
    if (jsonEncode(o.ava) != jsonEncode(widget.ava)) unawaited(_set());
    _sync();
  }

  void _sleep(bool v) {
    _asleep = v;
    if (!v) return _sync();
    if (_view == null) return;
    final old = _view!;
    for (final c in _wait.values) {
      c.complete(null);
    }
    _wait.clear();
    if (!_ready.isCompleted) _ready.complete(false);
    setState(() {
      _view = null;
      _shown = false;
      _ready = Completer();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _set() async {
    final v = _view;
    if (v == null) return;
    final s = await _json();
    if (_ready.isCompleted && mounted && _view == v) v.js('A.set($s)');
  }

  void _sync() {
    if (_view != null) return _view!.js('window.A&&A.go($_on)');
    if (_on && !_opening && !_asleep && LiveCard.alive(widget.ava)) unawaited(_open());
  }

  Future<void> _open() async {
    _opening = true;
    try {
      final page = await (_html ??= _page());
      final s = await _json();
      if (!mounted || _asleep) {
        _opening = false;
        return;
      }
      setState(() => _view = LiveView.open('$page<style>.avx{bottom:${widget.bottom}px;transform:scale(${widget.size / LiveCard.full});transform-origin:0 100%}</style><script>A.boot($s)</script></body></html>', _msg));
    } catch (_) {
      _html = null; // қозғалмайтын сурет қала береді
    }
    _opening = false;
  }

  void _msg(String m) {
    if (!mounted) return;
    final d = jsonDecode(m) as Map<String, dynamic>;
    if (d['ready'] != null) {
      if (!_ready.isCompleted) _ready.complete(true);
      unawaited(_set()); // ашылғанша таңдау өзгерген болуы мүмкін
      _view?.js('A.go($_on)');
      setState(() => _shown = true);
    }
    for (final k in const ['tiles', 'still']) {
      if (d[k] != null) _wait.remove(k)?.complete(d);
    }
  }

  @override
  void dispose() {
    if (widget.ctl?._s == this) widget.ctl?._s = null;
    if (!_ready.isCompleted) _ready.complete(false);
    _ready = Completer()..complete(false);
    _view?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.ava, bg = '${a['bg']}';
    final live = _view != null && _shown && LiveCard.alive(a);
    return SizedBox(
      height: widget.height,
      child: Stack(clipBehavior: Clip.none, children: [
        // Таңдау фонсыз фото не әріпке ауысса да бет ашық қалады, тек жасырылады
        if (_view != null) Positioned.fill(child: Offstage(offstage: !LiveCard.alive(a), child: IgnorePointer(child: _view!.widget))),
        // Бет дайын болғанша қозғалмайтын сурет үстінде тұрады: Android-та ашылып жатқан WebView ақ болып көрінеді
        if (!live) ...[
          if (bg.isNotEmpty)
            Positioned.fill(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black, Color(0x7A000000), Color(0x00000000)], stops: [.26, .59, .94]).createShader(r),
                child: bg == 'own'
                    ? ('${a['bgimg']}'.startsWith('data:') ? const SizedBox() : Image.network(Api.i.img('${a['bgimg']}'), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()))
                    : Image.asset('assets/ava/bg_$bg.webp', fit: BoxFit.cover),
              ),
            ),
          Positioned(
            left: LiveCard.left,
            bottom: widget.bottom,
            child: '${a['img']}'.startsWith('data:')
                ? ClipOval(child: Image.memory(base64Decode('${a['img']}'.split(',').last), width: widget.size, height: widget.size, fit: BoxFit.cover))
                : a['kind'] != 'photo' && a['kind'] != 'none' && '${a['img']}'.isEmpty
                    ? const SizedBox()
                    : Avatar(widget.name, img: '${a['img']}', size: widget.size),
          ),
        ],
        Positioned(
          left: LiveCard.left + widget.size + (widget.size < 80 ? 12 : 14),
          right: widget.right,
          bottom: widget.bottom,
          height: widget.size,
          child: Align(alignment: widget.size < 80 ? Alignment.centerLeft : const Alignment(-1, .7), child: widget.child),
        ),
      ]),
    );
  }
}
