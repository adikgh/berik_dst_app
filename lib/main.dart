import 'package:flutter/material.dart';

import 'api.dart';
import 'native.dart';
import 'notify.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'shift.dart';
import 'widgets/glass_bar.dart';
import 'widgets/ui.dart';

const kGreen = Color(0xFF0EA768);

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.i.load();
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
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: kGreen, primary: kGreen).copyWith(
      // Терезелер мен күнтізбе таза ақ: Material-дың сұр-жасыл реңкі админкаға ұқсамайды
      surface: Colors.white,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: Colors.white,
      surfaceContainerHigh: Colors.white,
      surfaceContainerHighest: kPill,
      secondaryContainer: kGreenBg,
    );
    return MaterialApp(
      title: 'Berik POS',
      navigatorKey: navKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        fontFamily: 'Nunito',
        iconTheme: const IconThemeData(size: 20, color: kInk),
        scaffoldBackgroundColor: kBg,
        appBarTheme: const AppBarTheme(
          backgroundColor: kBg,
          surfaceTintColor: kBg,
          scrolledUnderElevation: 0,
          elevation: 0,
          centerTitle: false,
          toolbarHeight: 60,
          titleTextStyle: TextStyle(fontFamily: 'Nunito', fontSize: 26, fontWeight: FontWeight.w600, color: kInk),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            backgroundColor: Colors.white,
            foregroundColor: kInk,
            side: const BorderSide(color: kLine),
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
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kLine)),
        ),
      ),
      // Бос жерді басса не тізімді сырғытса, пернетақта жабылады (iPhone-ның сан пернетақтасында жабатын батырма жоқ)
      scrollBehavior: const _Scroll(),
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      ),
      home: Api.i.token == null ? const LoginScreen() : const HomeScreen(),
    );
  }
}

class _Scroll extends MaterialScrollBehavior {
  const _Scroll();
  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(BuildContext context) => ScrollViewKeyboardDismissBehavior.onDrag;
}
