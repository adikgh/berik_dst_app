import 'package:flutter/material.dart';

import 'look.dart';
import 'api.dart';
import 'native.dart';
import 'notify.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'shift.dart';
import 'widgets/glass_bar.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.i.load();
  await Look.i.load();
  GlassBar.native = await Native.glass();
  try {
    await Notifier.i.init();
  } catch (_) {}
  Api.i.onLogout = () {
    Notifier.i.stop();
    Shift.i.stop();
    navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  };
  runApp(const DstApp());
}

class DstApp extends StatelessWidget {
  const DstApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Look.i, builder: (context, _) => _app());

  static final _light = ColorScheme.fromSeed(seedColor: kGreen, primary: kGreen);
  static final _dark = ColorScheme.fromSeed(seedColor: kGreen, primary: kGreen, onPrimary: Colors.white, brightness: Brightness.dark);

  Widget _app() {
    final scheme = ColorScheme.lerp(_light, _dark, Look.i.k).copyWith(
      brightness: Look.i.dark ? Brightness.dark : Brightness.light,
      onPrimary: Colors.white,
      onSurface: kInk,
      onSurfaceVariant: kText2,
      error: kRed,
      // Терезелер мен күнтізбе таза ақ: Material-дың сұр-жасыл реңкі админкаға ұқсамайды
      surface: kCard,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: kCard,
      surfaceContainerLow: kCard,
      surfaceContainer: kCard,
      surfaceContainerHigh: kCard,
      surfaceContainerHighest: kPill,
      secondaryContainer: kGreenBg,
    );
    return MaterialApp(
      title: 'Berik POS',
      navigatorKey: navKey,
      debugShowCheckedModeBanner: false,
      // Түстерді Look өзі біртіндеп ауыстырады
      themeAnimationDuration: Duration.zero,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        fontFamily: 'Nunito',
        iconTheme: IconThemeData(size: 20, color: kInk),
        scaffoldBackgroundColor: kBg,
        appBarTheme: AppBarTheme(
          backgroundColor: kBg,
          surfaceTintColor: kBg,
          scrolledUnderElevation: 0,
          elevation: 0,
          centerTitle: false,
          toolbarHeight: 60,
          titleTextStyle: TextStyle(fontFamily: 'Nunito', fontSize: 26, fontWeight: FontWeight.w600, color: kInk),
        ),
        cardTheme: CardThemeData(
          color: kCard,
          surfaceTintColor: kCard,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: kLine)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            backgroundColor: kCard,
            foregroundColor: kInk,
            side: BorderSide(color: kLine),
            textStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 15, fontWeight: FontWeight.w600),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            textStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 15, fontWeight: FontWeight.w600),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: kCard,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: kLine)),
        ),
      ),
      // Бос жерді басса не тізімді сырғытса, пернетақта жабылады (iPhone-ның сан пернетақтасында жабатын батырма жоқ)
      scrollBehavior: const _Scroll(),
      builder: (context, child) => AnnotatedRegion(value: Look.i.bars, child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      )),
      home: Api.i.token == null ? const LoginScreen() : const HomeScreen(),
    );
  }
}

class _Scroll extends MaterialScrollBehavior {
  const _Scroll();
  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(BuildContext context) => ScrollViewKeyboardDismissBehavior.onDrag;
}
