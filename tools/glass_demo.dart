import 'package:berik_dst/native.dart';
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
  bool _mini = false;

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
          items: _i == 2
              ? const [
                  BarItem('Статистика', Icons.bar_chart, Icons.bar_chart, 'chart.bar.fill'),
                  BarItem('Команда', Icons.group_outlined, Icons.group, 'person.2.fill'),
                  BarItem('Тапсырыстар', Icons.receipt_long_outlined, Icons.receipt_long, 'list.bullet.rectangle.fill', 12),
                  BarItem('Тағы', Icons.more_horiz, Icons.more_horiz, 'ellipsis'),
                ]
              : const [
                  BarItem('Жұмыс', Icons.badge_outlined, Icons.badge, 'person.crop.circle.badge.checkmark'),
                  BarItem('Тапсырма', Icons.checklist_outlined, Icons.checklist, 'checklist', 3),
                  BarItem('Раздача', Icons.shopping_bag_outlined, Icons.shopping_bag, 'bag.fill', 8),
                  BarItem('Тағы', Icons.more_horiz, Icons.more_horiz, 'ellipsis'),
                ],
        ),
      );
}
