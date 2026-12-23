import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'native.dart';

/// Тақырып: auto (телефонның өз баптауы), light, dark. Таңдау «Аккаунт» бетінде
class Look extends ChangeNotifier with WidgetsBindingObserver {
  Look._();
  static final Look i = Look._();

  String mode = 'auto';
  bool _dark = false;
  bool get dark => _dark;

  /// Қараңғылық 0..1: ауысқанда бірден емес, біртіндеп өтеді (user 2026-12-23: «плавный переход»)
  double _k = 0, _from = 0;
  double get k => _k;
  static const _slow = Duration(milliseconds: 420);
  late final Ticker _ticker = Ticker(_step);

  Future<void> load() async {
    final m = (await SharedPreferences.getInstance()).getString('theme');
    if (const ['auto', 'light', 'dark'].contains(m)) mode = m!;
    WidgetsBinding.instance.addObserver(this);
    _dark = _want;
    _k = _dark ? 1 : 0;
    Native.look(mode);
  }

  bool get _want => mode == 'auto' ? WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark : mode == 'dark';

  Future<void> set(String m) async {
    mode = m;
    Native.look(m);
    _apply();
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString('theme', m);
  }

  @override
  void didChangePlatformBrightness() => _apply();

  void _apply() {
    if (_dark == _want) return;
    _dark = _want;
    _from = _k;
    _ticker.stop();
    if (WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations) return _paint(_dark ? 1 : 0);
    _ticker.start();
  }

  void _step(Duration t) {
    final x = (t.inMicroseconds / _slow.inMicroseconds).clamp(0.0, 1.0);
    if (x == 1) _ticker.stop();
    _paint(_from + ((_dark ? 1 : 0) - _from) * Curves.easeInOut.transform(x));
  }

  void _paint(double k) {
    _k = k;
    notifyListeners();
    // Түстер ортақ айнымалыдан алынады, сондықтан ашық тұрған беттердің бәрі орнында қайта салынады (орны мен жазғаны сақталады)
    void again(Element e) {
      e.markNeedsBuild();
      e.visitChildren(again);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(again);
  }

  SystemUiOverlayStyle get bars => _dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
}

/// Статус түсі қараңғы картада да оқылсын: жазуы ақшылданады
Color onCard(Color c) => Color.lerp(c, Color.lerp(c, Colors.white, .42), Look.i.k)!;

Color _c(int light, int dark) => switch (Look.i.k) { 0 => Color(light), 1 => Color(dark), final k => Color.lerp(Color(light), Color(dark), k)! };

const kGreen = Color(0xFF0EA768);

/// Түстер веб-админканікі: жарығы assets/css/berik_admin.css, қараңғысы assets/css/theme.css (--bp-*)
Color get kBg => _c(0xFFF6F7F5, 0xFF0F1311);
Color get kCard => _c(0xFFFFFFFF, 0xFF171C19);
Color get kLine => _c(0xFFE6E8E4, 0xFF2A322D);
Color get kPill => _c(0xFFF1F3F0, 0xFF212824);
Color get kInk => _c(0xFF1C1F1D, 0xFFE7EBE8);
Color get kText2 => _c(0xFF545A56, 0xFFB4BCB7);
Color get kMuted => _c(0xFF767C78, 0xFF8C958F);
Color get kGreenH => _c(0xFF0C8F59, 0xFF3FD08F);
Color get kGreenInk => _c(0xFF08794B, 0xFF3FD08F);

/// Карта үстіндегі жасыл жазу мен белгі (батырма мен жолақ әрқашан kGreen)
Color get kGreenT => _c(0xFF0EA768, 0xFF35CC8A);
Color get kGreenBg => _c(0xFFE3F5EC, 0xFF14301F);
Color get kRed => _c(0xFFDC2626, 0xFFFF7B74);
Color get kRedBg => _c(0xFFFDECED, 0xFF3A1C1C);
Color get kAmber => _c(0xFF9A5B00, 0xFFF0B45A);
Color get kBlue => _c(0xFF1F75A8, 0xFF6CB8E6);
Color get kBlueBg => _c(0xFFEEF6FB, 0xFF172A36);
Color get kBlueLine => _c(0xFFCFE3F0, 0xFF27475A);

/// Сары ескерту
Color get kWarnBg => _c(0xFFFFF3E0, 0xFF35270F);
Color get kWarn => _c(0xFFB26A00, 0xFFF0B45A);
Color get kNoteBg => _c(0xFFFFFBE6, 0xFF302B12);
Color get kNote => _c(0xFF6B5500, 0xFFE9D27A);

/// Ішкі мәзірдің сұр жолағы мен ондағы таңдалған белгі
Color get kTrack => _c(0xFFF2F5F8, 0xFF1B211E);
Color get kThumb => _c(0xFFFFFFFF, 0xFF343D38);

/// Әлсіз белгі, көрсеткіш, өшірулі батырма
Color get kFaint => _c(0xFFC3C6CC, 0xFF56605A);
Color get kOff => _c(0xFFB9C1BB, 0xFF3A433E);

/// Ақ жазулы қара батырма («Кеттім») және қызыл батырма
Color get kDark => _c(0xFF1C1F1D, 0xFF303934);
Color get kDanger => _c(0xFFDC2626, 0xFFD13B36);
