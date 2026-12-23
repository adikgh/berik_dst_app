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
static const _steps = [(1, 390.0, 0), (2, 390.0, 0), (1, 402.0, 0), (1, 375.0, 1), (0, 390.0, 2), (3, 390.0, 0), (1, 430.0, 0)];

  @override
  void initState() {
    super.initState();
    Timer.periodic(const Duration(seconds: 22), (_) => mounted ? setState(() => _n++) : null);
  }

  @override
  Widget build(BuildContext context) {
    final (i, w, uz) = _steps[_n % _steps.length];
    Widget bar(int v) => GlassBar(
          key: ValueKey('$v$uz$w'),
          variant: v,
          index: i,
          onTap: (_) {},
          onPlus: () {},
          items: [for (final (k, s) in const [['Аналитика', 'Тапсырыс', 'Отчет', 'Аккаунт'], ['Аналитика', 'Буйрутма', 'Отчет', 'Аккаунт'], ['Analitika', 'Buyurtma', 'Hisobot', 'Akkaunt']][uz].indexed) BarItem(s, const [Far.chartPie, Far.receipt, Far.poll, Far.user][k], k == 1 ? 12 : 0)],
        );
    return Scaffold(
      backgroundColor: const Color(0xFF151917),
      body: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        for (final v in const [8, 10, 13, 17]) ...[Text('v$v', style: const TextStyle(color: Colors.white54)), SizedBox(width: w, child: bar(v)), const SizedBox(height: 30)],
      ]),
    );
  }
}
