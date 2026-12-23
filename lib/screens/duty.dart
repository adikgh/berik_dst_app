import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../look.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';

/// Смена қою (Админ, user 2026-12-23): күнді таңдап, кім жұмыста екенін белгілейді. Админдегі Смена бетімен бір дерек (сервер: api/admin.php)
class DutyScreen extends StatefulWidget {
  const DutyScreen({super.key});

  @override
  State<DutyScreen> createState() => _DutyScreenState();
}

class _DutyScreenState extends State<DutyScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _day = '';
  bool _wait = false;
  Timer? _timer;

  /// Сақталып жатқан адамдар: жауап келгенше тізім жаңартылмайды
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final day = _day;
    try {
      final d = await Api.i.get('duty', {if (day.isNotEmpty) 'day': day});
      if (!mounted || day != _day || _busy.isNotEmpty) return;
      setState(() {
        _d = d;
        _err = null;
        _wait = false;
      });
    } catch (e) {
      if (!mounted || day != _day) return;
      setState(() {
        _err = e;
        _wait = false;
      });
    }
  }

  void _go(String day) {
    setState(() {
      _day = day;
      _wait = true;
    });
    _load();
  }

  Future<void> _set(Map<String, dynamic> p, bool on) async {
    final id = (p['id'] as num).toInt();
    if (_busy.contains(id)) return;
    // Программадан «Келдім» басқан адамды абайсызда алып тастамасын
    if (!on && (p['in'] as num) > 0) {
      final ok = await askSheet(context,
          title: tw('${p['name']} сменадан алынсын ба?', 'Убрать из смены: ${p['name']}?', 'Remove ${p['name']} from the shift?', '${p['name']} smenadan olinsinmi?', '${p['name']} сменадан алынсынбы?'),
          text: tw('Бұл адам ${hm((p['in'] as num).toInt())} уақытында келгенін белгілеген. Алып тастасаңыз, сол күнгі жалақысы есептелмейді.', 'Сотрудник отметил приход в ${hm((p['in'] as num).toInt())}. Если убрать, зарплата за этот день не начислится.',
              'This person marked arrival at ${hm((p['in'] as num).toInt())}. If removed, no pay is counted for the day.', 'Xodim ${hm((p['in'] as num).toInt())} da kelganini belgilagan. Olib tashlasangiz, shu kungi ish haqi hisoblanmaydi.', 'Бул адам ${hm((p['in'] as num).toInt())} убагында келгенин белгилеген. Алып салсаңыз, ошол күнкү айлыгы эсептелбейт.'),
          ok: tw('Алып тастау', 'Убрать', 'Remove', 'Olib tashlash', 'Алып салуу'),
          danger: true);
      if (!ok || !mounted) return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      p['on'] = on;
      _busy.add(id);
    });
    try {
      await Api.i.post('duty_set', {'id': id, 'day': _d!['day'], 'on': on ? 1 : 0});
    } catch (e) {
      if (!mounted) return;
      setState(() => p['on'] = !on);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    if (!mounted) return;
    setState(() => _busy.remove(id));
    if (_busy.isEmpty) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Смена', 'Смена', 'Shift', 'Smena', 'Смена'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: listPad(context), children: [
                DayNav(day: _day.isEmpty ? '${d['day']}' : _day, today: '${d['today']}', onTap: _go),
                const SizedBox(height: 12),
                if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: TextStyle(color: kRed))),
                AnimatedOpacity(
                  opacity: _wait ? .45 : 1,
                  duration: const Duration(milliseconds: 220),
                  child: IgnorePointer(ignoring: _wait, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _body(d))),
                ),
              ]),
            ),
    );
  }

  List<Widget> _body(Map<String, dynamic> d) {
    final groups = List<Map<String, dynamic>>.from(d['groups'] as List);
    if (groups.isEmpty) {
      return [EmptyBox(Fal.userClock, tw('Смена қоятын адам жоқ. Жұмысшыларды директор тізімге қосады', 'Некого ставить в смену. Сотрудников добавляет директор', 'No one to put on shift. The director adds employees', 'Smenaga qo‘yiladigan odam yo‘q. Xodimlarni direktor qo‘shadi', 'Сменага коё турган адам жок. Кызматкерлерди директор кошот'))];
    }
    List<Map<String, dynamic>> ppl(Map<String, dynamic> g) => List<Map<String, dynamic>>.from(g['people'] as List);
    final all = [for (final g in groups) ...ppl(g)];
    final on = all.where((p) => p['on'] == true).length;
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Expanded(child: Text(tw('Сменада', 'В смене', 'On shift', 'Smenada', 'Сменада'), style: const TextStyle(fontSize: 16, color: Colors.white))),
          Text('$on / ${all.length}', style: const TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w600, color: Colors.white)),
        ]),
      ),
      for (final g in groups) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
          child: Row(children: [
            Expanded(child: Text(roleName(g['name']), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            Text('${ppl(g).where((p) => p['on'] == true).length} / ${ppl(g).length}', style: TextStyle(fontSize: 14, color: kMuted)),
          ]),
        ),
        Card(
          child: Column(children: [
            for (final (i, p) in ppl(g).indexed) ...[if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: kLine), _person(p)],
          ]),
        ),
      ],
    ];
  }

  Widget _person(Map<String, dynamic> p) {
    final on = p['on'] == true;
    final came = (p['in'] as num).toInt(), left = (p['out'] as num).toInt(), h = p['hours'] as num;
    final sub = [
      if (came > 0) left > 0 ? '${hm(came)} – ${hm(left)}' : tw('${hm(came)} келді', 'пришёл в ${hm(came)}', 'arrived at ${hm(came)}', '${hm(came)} da keldi', '${hm(came)} келди'),
      if (h > 0) tw('${qtyFmt(h)} сағат', '${qtyFmt(h)} ч', '${qtyFmt(h)} h', '${qtyFmt(h)} soat', '${qtyFmt(h)} саат'),
    ].join(' · ');
    return Semantics(
      toggled: on,
      label: '${p['name']}',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _set(p, !on),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${p['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 13, color: kMuted)),
              ]),
            ),
            ExcludeSemantics(child: Switch.adaptive(value: on, activeTrackColor: kGreen, onChanged: (v) => _set(p, v))),
          ]),
        ),
      ),
    );
  }
}
