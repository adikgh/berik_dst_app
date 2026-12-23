import 'package:berik_dst/native.dart';
import 'package:berik_dst/widgets/fa.dart';
import 'package:berik_dst/widgets/glass_bar.dart';
import 'package:flutter/material.dart';

/// Шыны мәзірді серверсіз көру: .github/workflows/glass.yml осыны iOS симуляторында ашып, суретке түсіреді
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GlassBar.native = await Native.glass();
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: _Demo()));
}

class _Demo extends StatefulWidget {
  const _Demo();
  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  int _i = 0;
  bool _mini = false, _open = false;

  @override
  void initState() {
    super.initState();
    // Алдымен қалыпты, 45 секундта кішірейген күйі
    Future.delayed(const Duration(seconds: 45), () {
      if (mounted) setState(() => _mini = true);
    });
    // 90 секундтан кейін Директордың мәзіріне ауысып, үшінші бетті таңдайды: атаулар мен таңдау Flutter жағынан өтетінін көрсетеді
    Future.delayed(const Duration(seconds: 90), () {
      if (mounted) setState(() => _i = 2);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        backgroundColor: const Color(0xFFF4F5F7),
        appBar: AppBar(title: Text('native: ${GlassBar.native}, tab: $_i')),
        body: ListView(padding: listPad(context), children: [
          for (var i = 0; i < 14; i++)
            Container(
              height: 76,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: i.isEven ? Colors.white : const Color(0xFF0EA768), borderRadius: BorderRadius.circular(16)),
              child: Text('A$i   Филадельфия, Калифорния сет', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
        ]),
        bottomNavigationBar: GlassBar(
          index: _i,
          mini: _mini,
          onTap: (i) => setState(() => _i = i),
          onPlus: _i == 2 ? () => setState(() => _open = !_open) : null,
          plusOpen: _open,
          items: _i == 2
              ? const [
                  BarItem('Analitika', Fal.chartPie),
                  BarItem('Buyurtma', Fal.receipt, 12),
                  BarItem('Hisobot', Far.poll),
                  BarItem('Hisob', Far.user),
                ]
              : const [
                  BarItem('Жеткізу', Fal.motorcycle, 8),
                  BarItem('Кезек', Fal.listOl),
                  BarItem('Тарих', Fal.history),
                  BarItem('Жалақы', Fal.wallet),
                  BarItem('Тағы', Fal.bars),
                ],
        ),
      );
}
