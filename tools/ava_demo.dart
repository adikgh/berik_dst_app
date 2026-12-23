import 'dart:async';
import 'dart:typed_data';

import 'package:berik_dst/look.dart';
import 'package:berik_dst/screens/avatar.dart';
import 'package:berik_dst/widgets/live/card.dart';
import 'package:berik_dst/widgets/ui.dart';
import 'package:flutter/material.dart';

/// Аватар мен фонды нағыз iOS WebView-де тексеру (glass.yml: demo = ava): карточкалар, 60 секундтан кейін таңдау терезесі
void main() => runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: _Demo()));

class _Demo extends StatefulWidget {
  const _Demo();
  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  final _c = [LiveCtl(), LiveCtl(), LiveCtl()];
  final _a = <Ava>[
    {'kind': 'live', 'id': 'g_cat', 'hat': 'crown', 'mood': 'idle', 'bg': 'lamp', 'bgimg': '', 'img': ''},
    {'kind': 'film', 'id': 'lion', 'hat': 'none', 'mood': 'idle', 'bg': 'lake', 'bgimg': '', 'img': ''},
    {'kind': 'look', 'id': 'tiger', 'hat': 'none', 'mood': 'idle', 'bg': '', 'bgimg': '', 'img': ''},
  ];
  final _still = <Uint8List?>[];
  String _log = '…';

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    await Future<void>.delayed(const Duration(seconds: 3));
    for (final c in _c) {
      final s = await c.still();
      if (mounted) setState(() => _still.add(s));
    }
    final t = await _c[0].tiles('g_cat', 'crown');
    if (mounted) setState(() => _log = 'tiles ${t?.$1.length} ${t?.$2.length}');
    await Future<void>.delayed(const Duration(seconds: 45));
    if (mounted) unawaited(showSheet<Object?>(context, (_) => AvatarSheet(ava: _a[0], name: 'Айгүл Серікова', head: const Text('Айгүл Серікова')), grab: false));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kBg,
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
            for (final (i, a) in _a.indexed)
              Card(clipBehavior: Clip.antiAlias, color: kCard, child: LiveCard(ava: a, name: 'Айгүл', height: a['bg'] == '' ? 140 : 236, ctl: _c[i], child: const Text('Айгүл Серікова', style: TextStyle(fontSize: 20)))),
            Row(children: [for (final s in _still) s == null ? const Text('жоқ ') : Image.memory(s, width: 80), Text(_log)]),
          ]),
        ),
      );
}
