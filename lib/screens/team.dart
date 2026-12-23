import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';

const _stClr = {'on': kGreen, 'away': kAmber, 'out': kText2, 'miss': kRed, 'none': Color(0xFF8A908C)};

/// Курьерге тапсырма берілмейді, оның программасында «Тапсырма» жоқ (user 2026-12-23)
const _courier = 'Курьер';

/// Команда: бүгін кім жұмыста, кім сыртта, және адамдарға тапсырма беру (админдегі Келу-кету мен Тапсырма)
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  int _tab = 0;
  Timer? _timer;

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
    try {
      final d = await Api.i.get('team');
      if (!mounted) return;
      setState(() {
        _d = d;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  List<Map<String, dynamic>> _l(String k) => List<Map<String, dynamic>>.from(_d![k] as List);

  Future<void> _add([String who = '']) async {
    final ok = await showSheet<bool>(context, (_) => _TaskForm(_d!, who));
    if (ok == true) {
      setState(() => _tab = 1);
      await _load();
    }
  }

  Future<void> _del(Map<String, dynamic> t) async {
    final ok = await askSheet(context, title: tw('Тапсырманы алып тастау керек пе?', 'Убрать задачу?', 'Remove the task?', 'Vazifa olib tashlansinmi?', 'Тапшырманы алып саласызбы?'), text: '${t['title']}', ok: tw('Алып тастау', 'Убрать', 'Remove', 'Olib tashlash', 'Алып салуу'), danger: true);
    if (ok != true) return;
    try {
      await Api.i.post('team_task_del', {'id': t['id']});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Команда', 'Команда', 'Team', 'Jamoa', 'Команда'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: listPad(context), children: [
                _counts(d['cnt'] as Map<String, dynamic>),
                const SizedBox(height: 12),
                SubMenu([(tw('Адамдар', 'Люди', 'People', 'Odamlar', 'Адамдар'), 0), (tw('Тапсырма', 'Задачи', 'Tasks', 'Vazifalar', 'Тапшырма'), _l('tasks').where((t) => t['done'] != true).length)], _tab, (i) => setState(() => _tab = i)),
                const SizedBox(height: 12),
                if (_tab == 0) _people() else ..._tasks(),
              ]),
            ),
    );
  }

  Widget _counts(Map<String, dynamic> c) {
    Widget x(String k, String n, [Color? clr]) => Expanded(
          child: Column(children: [
            Text('${c[k]}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: (c[k] as num) > 0 ? clr : null)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: const TextStyle(fontSize: 12, color: kMuted))),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Row(children: [
          x('on', tw('жұмыста', 'на работе', 'at work', 'ishda', 'жумушта'), kGreen),
          x('away', tw('қазір сыртта', 'сейчас вне', 'out now', 'hozir tashqarida', 'азыр сыртта'), _stClr['away']),
          x('late', tw('кешікті', 'опоздали', 'late', 'kechikdi', 'кечикти'), _stClr['miss']),
          x('none', tw('келмеді', 'не пришли', 'absent', 'kelmadi', 'келген жок')),
        ]),
      ),
    );
  }

  Widget _people() {
    final l = _l('people');
    if (l.isEmpty) return EmptyBox(Fal.users, tw('Адам жоқ', 'Нет людей', 'No people', 'Odam yo‘q', 'Адам жок'));
    const ord = {'away': 0, 'on': 1, 'miss': 2, 'out': 3, 'none': 4};
    final s = [...l]..sort((a, b) => ord[a['st']]!.compareTo(ord[b['st']]!));
    return Card(
      child: Column(children: [
        for (var i = 0; i < s.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: kLine),
          _person(s[i]),
        ],
      ]),
    );
  }

  Widget _person(Map<String, dynamic> p) {
    final st = '${p['st']}';
    final name = {
      'on': tw('жұмыста', 'на работе', 'at work', 'ishda', 'жумушта'),
      'away': tw('сыртта', 'вне зоны', 'outside', 'tashqarida', 'сыртта'),
      'out': tw('кетті', 'ушёл', 'left', 'ketdi', 'кетти'),
      'miss': tw('кетуін белгілемеді', 'уход не отмечен', 'did not mark leaving', 'ketishini belgilamadi', 'кеткенин белгилеген жок'),
      'none': tw('келмеді', 'не пришёл', 'absent', 'kelmadi', 'келген жок'),
    }[st]!;
    final info = <String>[
      if ((p['in'] as num) > 0) '${hm((p['in'] as num).toInt())} – ${(p['out'] as num) > 0 ? hm((p['out'] as num).toInt()) : '...'}',
      if ((p['min'] as num) > 0) dur((p['min'] as num).toInt()),
    ].join(' · ');
    final outs = List<Map<String, dynamic>>.from(p['outs'] as List? ?? []);
    final away = (p['away'] as num).toInt();
    return InkWell(
      onTap: () => _open(p, name, outs),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Text(roleName(p['role']), style: const TextStyle(fontSize: 13, color: kMuted)),
              if (info.isNotEmpty) Text(info, style: const TextStyle(fontSize: 13)),
              if (outs.isNotEmpty)
                Text(tw('${outs.length} рет шықты, ${dur(away)}', 'выходил ${outs.length} раз, ${dur(away)}', 'went out: ${outs.length}, ${dur(away)}', '${outs.length} marta chiqdi, ${dur(away)}', '${outs.length} жолу чыкты, ${dur(away)}'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: kAmber)),
              if ((p['late'] as num) > 0) Text(tw('${dur((p['late'] as num).toInt())} кешікті', 'опоздал на ${dur((p['late'] as num).toInt())}', 'late by ${dur((p['late'] as num).toInt())}', '${dur((p['late'] as num).toInt())} kechikdi', '${dur((p['late'] as num).toInt())} кечикти'), style: TextStyle(fontSize: 13, color: _stClr['miss'])),
            ]),
          ),
          Tag(name, _stClr[st]!),
        ]),
      ),
    );
  }

  /// Адамның бүгінгі күні: қашан келді, қашан шықты, қанша уақыт сыртта болды
  Future<void> _open(Map<String, dynamic> p, String st, List<Map<String, dynamic>> outs) async {
    Widget row(IconData i, Color c, String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Ico(i, size: 16, color: c),
            const SizedBox(width: 12),
            Expanded(child: Text(a, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            Text(b, style: const TextStyle(fontSize: 15, color: kText2)),
          ]),
        );
    final came = (p['in'] as num).toInt(), left = (p['out'] as num).toInt();
    final task = await showSheet<bool>(
      context,
      (ctx) => SheetBox(title: '${p['name']}', children: [
        Text('${roleName(p['role'])} · $st', style: const TextStyle(fontSize: 15, color: kMuted)),
        const SizedBox(height: 8),
        if (came > 0) row(Far.signIn, kGreen, hm(came), tw('келді', 'пришёл', 'arrived', 'keldi', 'келди')),
        for (final o in outs)
          row(
              Far.walking,
              kAmber,
              '${hm((o['from'] as num).toInt())} – ${(o['to'] as num) > 0 ? hm((o['to'] as num).toInt()) : tw('әлі сыртта', 'ещё не вернулся', 'still outside', 'hali tashqarida', 'али сыртта')}',
              dur((((o['to'] as num) > 0 ? o['to'] as num : _d!['now'] as num? ?? DateTime.now().millisecondsSinceEpoch ~/ 1000) - (o['from'] as num)) ~/ 60)),
        if (came > 0 && outs.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tw('Бүгін орнынан шықпады', 'Сегодня не выходил', 'Has not gone out today', 'Bugun joyidan chiqmadi', 'Бүгүн ордунан чыккан жок'), style: const TextStyle(color: kMuted))),
        if (left > 0) row(Far.signOut, kText2, hm(left), tw('кетті', 'ушёл', 'left', 'ketdi', 'кетти')),
        if (p['role'] != _courier) ...[
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: () => Navigator.pop(ctx, true), icon: const Ico(Far.plus, size: 16), label: Text(tw('Тапсырма беру', 'Дать задачу', 'Give a task', 'Vazifa berish', 'Тапшырма берүү'))),
        ],
      ]),
    );
    if (task == true) await _add('u:${p['id']}');
  }

  List<Widget> _tasks() {
    final l = _l('tasks');
    return [
      FilledButton.icon(onPressed: () => _add(), icon: const Ico(Far.plus), label: Text(tw('Тапсырма беру', 'Дать задачу', 'Give a task', 'Vazifa berish', 'Тапшырма берүү'))),
      if (l.isEmpty) EmptyBox(Fal.tasks, tw('Бүгінге тапсырма жоқ', 'На сегодня задач нет', 'No tasks for today', 'Bugunga vazifa yo‘q', 'Бүгүнкүгө тапшырма жок')),
      for (final t in l) ...[
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Ico(t['done'] == true ? Far.checkCircle : Far.circle, color: t['done'] == true ? kGreen : kMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t['title']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(
                      [
                        '${t['who']}'.isEmpty ? tw('Бәріне', 'Всем', 'Everyone', 'Hammaga', 'Баарына') : '${t['who']}',
                        if (t['rep'] == 'd') tw('күн сайын', 'каждый день', 'every day', 'har kuni', 'күн сайын'),
                        if (t['rep'] == 'w') tw('апта сайын', 'каждую неделю', 'every week', 'har hafta', 'апта сайын'),
                        if ('${t['till']}'.isNotEmpty) tw('${t['till']}-ге дейін', 'до ${t['till']}', 'by ${t['till']}', '${t['till']} gacha', '${t['till']} чейин'),
                      ].join(' · '),
                      style: const TextStyle(fontSize: 13, color: kMuted)),
                  if (t['done'] == true)
                    Text('${t['done_by']}, ${hm((t['done_at'] as num).toInt())}${'${t['done_note']}'.isEmpty ? '' : ' · ${t['done_note']}'}', style: const TextStyle(fontSize: 13, color: kGreen))
                  else if (t['late'] == true)
                    Text(tw('Мерзімі өтті', 'Срок прошёл', 'Overdue', 'Muddati o‘tgan', 'Мөөнөтү өттү'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _stClr['miss'])),
                ]),
              ),
              IconButton(onPressed: () => _del(t), icon: const Ico(Far.times, size: 20, color: kMuted), tooltip: tw('Алып тастау', 'Убрать', 'Remove', 'Olib tashlash', 'Алып салуу')),
            ]),
          ),
        ),
      ],
    ];
  }
}

class _TaskForm extends StatefulWidget {
  final Map<String, dynamic> d;
  final String who;
  const _TaskForm(this.d, this.who);

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  final _title = TextEditingController();
  final _note = TextEditingController();
  late String? _who = widget.who.isNotEmpty ? widget.who : (widget.d['all'] == true ? '' : null);
  int _rep = 0;
  late String _day = '${widget.d['day']}';
  String _till = '';
  bool _busy = false;
  String? _err;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Api.i.post('team_task', {'title': _title.text.trim(), 'note': _note.text.trim(), 'who': _who, 'rep': const ['', 'd', 'w'][_rep], 'day': _day, 'till': _till});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _err = errText(e);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = List<Map<String, dynamic>>.from(widget.d['groups'] as List).where((g) => g['name'] != _courier);
    final people = List<Map<String, dynamic>>.from(widget.d['people'] as List).where((p) => p['role'] != _courier);
    return SheetBox(title: tw('Тапсырма беру', 'Дать задачу', 'Give a task', 'Vazifa berish', 'Тапшырма берүү'), children: [
      TextField(controller: _title, maxLength: 200, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: tw('Не істеу керек', 'Что сделать', 'What to do', 'Nima qilish kerak', 'Эмне кылуу керек'), counterText: '')),
      const SizedBox(height: 10),
      TextField(controller: _note, maxLines: 2, minLines: 1, decoration: InputDecoration(labelText: tw('Толығырақ (міндетті емес)', 'Подробнее (необязательно)', 'Details (optional)', 'Batafsil (ixtiyoriy)', 'Толугураак (милдеттүү эмес)'))),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _who,
        isExpanded: true,
        decoration: InputDecoration(labelText: tw('Кімге', 'Кому', 'To whom', 'Kimga', 'Кимге')),
        items: [
          if (widget.d['all'] == true) DropdownMenuItem(value: '', child: Text(tw('Бәріне (біреуі орындаса жеткілікті)', 'Всем (достаточно одного)', 'Everyone (one person is enough)', 'Hammaga (bittasi bajarsa yetarli)', 'Баарына (бирөө аткарса жетиштүү)'), overflow: TextOverflow.ellipsis)),
          for (final g in groups) DropdownMenuItem(value: 'p:${g['k']}', child: Text(tw('${roleName(g['name'])} · бәріне', '${roleName(g['name'])} · всем', '${roleName(g['name'])} · everyone', '${roleName(g['name'])} · hammaga', '${roleName(g['name'])} · баарына'), overflow: TextOverflow.ellipsis)),
          for (final p in people) DropdownMenuItem(value: 'u:${p['id']}', child: Text('${p['name']} · ${roleName(p['role'])}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _who = v),
      ),
      const SizedBox(height: 12),
      SubMenu([(tw('Бір рет', 'Один раз', 'Once', 'Bir marta', 'Бир жолу'), 0), (tw('Күн сайын', 'Каждый день', 'Every day', 'Har kuni', 'Күн сайын'), 0), (tw('Апта сайын', 'Каждую неделю', 'Every week', 'Har hafta', 'Апта сайын'), 0)], _rep, (i) => setState(() => _rep = i)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            icon: const Ico(Far.calendarAlt, size: 20),
            label: Text(dmy(_day)),
            onPressed: () async {
              final min = DateTime.parse('${widget.d['day']}');
              final d = await showDatePicker(context: context, initialDate: DateTime.parse(_day), firstDate: min, lastDate: min.add(const Duration(days: 365)));
              if (d != null) setState(() => _day = ymd(d));
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            icon: const Ico(Far.clock, size: 20),
            label: Text(_till.isEmpty ? tw('Уақытсыз', 'Без времени', 'No time', 'Vaqtsiz', 'Убакытсыз') : tw('$_till-ге дейін', 'до $_till', 'by $_till', '$_till gacha', '$_till чейин')),
            onPressed: () async {
              final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 18, minute: 0), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!));
              setState(() => _till = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
            },
          ),
        ),
      ]),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, style: const TextStyle(color: kRed))),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy || _who == null || _title.text.trim().isEmpty ? null : _save, child: Text(tw('Беру', 'Дать', 'Give', 'Berish', 'Берүү'))),
    ]);
  }
}
