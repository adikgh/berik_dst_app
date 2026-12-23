import 'dart:async';

import 'package:berik_dst/look.dart';
import 'package:berik_dst/native.dart';
import 'package:berik_dst/widgets/fa.dart';
import 'package:berik_dst/widgets/glass_bar.dart';
import 'package:flutter/material.dart';

/// Шыны мәзірді серверсіз көру: .github/workflows/glass.yml осыны iOS симуляторында ашып, суретке түсіреді
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GlassBar.native = await Native.glass();
  await Look.i.set('dark');
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: _Demo()));
}

class _Demo extends StatefulWidget {
  const _Demo();
  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  int _n = 0;
  static const _steps = [(1, false), (2, false), (0, false), (3, false), (1, true), (2, true)];

  @override
  void initState() {
    super.initState();
    Timer.periodic(const Duration(seconds: 22), (_) => mounted ? setState(() => _n++) : null);
  }

  @override
  Widget build(BuildContext context) {
    final (i, uz) = _steps[_n % _steps.length];
    Widget bar(int v) => GlassBar(
          key: ValueKey('$v$uz'),
          variant: v,
          index: i,
          onTap: (_) {},
          onPlus: () {},
          items: uz
              ? const [BarItem('Аналитика', Far.chartPie), BarItem('Буйрутма', Far.receipt, 12), BarItem('Отчет', Far.poll), BarItem('Аккаунт', Far.user)]
              : const [BarItem('Аналитика', Far.chartPie), BarItem('Тапсырыс', Far.receipt, 3), BarItem('Отчет', Far.poll), BarItem('Аккаунт', Far.user)],
        );
    return Scaffold(
      backgroundColor: const Color(0xFF151917),
      body: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        for (final v in const [0, 1, 2, 3]) ...[Text('v$v', style: const TextStyle(color: Colors.white54)), bar(v), const SizedBox(height: 30)],
      ]),
    );
  }
}
