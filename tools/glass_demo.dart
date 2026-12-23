import 'dart:async';

import 'package:berik_dst/look.dart';
import 'package:berik_dst/native.dart';
import 'package:berik_dst/widgets/fa.dart';
import 'package:berik_dst/widgets/glass_bar.dart';
import 'package:flutter/material.dart';

/// Шыны мәзірді серверсіз көру: .github/workflows/glass.yml осыны iOS симуляторында ашып, суретке түсіреді.
/// Әр жолда бір ен мен бір тіл, төртіншісі «+»-сіз мәзір; таңдалған батырма мен тақырып ауысып тұрады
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
  static const _rows = [
    (390.0, ['Аналитика', 'Тапсырыс', 'Отчет', 'Аккаунт']),
    (375.0, ['Аналитика', 'Буйрутма', 'Отчет', 'Аккаунт']),
    (402.0, ['Analitika', 'Buyurtma', 'Hisobot', 'Akkaunt']),
    (402.0, ['Раздача', 'Смена', 'Отчет', 'Аккаунт']),
    (320.0, ['Analytics', 'Orders', 'Reports', 'Account']),
  ];

  @override
  void initState() {
    super.initState();
    Timer.periodic(const Duration(seconds: 18), (_) {
      if (!mounted) return;
      setState(() => _n++);
      Look.i.set(_n % 6 < 3 ? 'dark' : 'light');
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _n % 6 < 3 ? const Color(0xFF151917) : const Color(0xFFF3F5F4),
        body: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          for (final (r, (w, names)) in _rows.indexed) ...[
            SizedBox(
              width: w,
              child: GlassBar(
                key: ValueKey(r),
                index: const [1, 2, 0, 3][_n % 4],
                mini: r == 0 && _n % 6 == 2,
                onTap: (_) {},
                onPlus: r == 3 ? null : () {},
                items: [for (final (k, s) in names.indexed) BarItem(s, const [Far.chartPie, Far.receipt, Far.poll, Far.user][k], k == 1 ? (r == 1 ? 3 : 12) : 0)],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ]),
      );
}
