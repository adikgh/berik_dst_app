import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';

const _stClr = {'on': kGreen, 'away': Color(0xFF9A5B00), 'out': Color(0xFF545A56), 'miss': Color(0xFFC93A3A), 'none': Color(0xFF8A908C)};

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
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, backgroundColor: Colors.white, builder: (_) => _TaskForm(_d!, who));
    if (ok == true) {
      setState(() => _tab = 1);
      await _load();
    }
  }

  Future<void> _del(Map<String, dynamic> t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tw('Тапсырманы алып тастау керек пе?', 'Убрать задачу?')),
        content: Text('${t['title']}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tw('Болдырмау', 'Отмена'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tw('Алып тастау', 'Убрать'))),
        ],
      ),
    );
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
      appBar: AppBar(title: Text(tw('Команда', 'Команда'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: listPad(context), children: [
                _counts(d['cnt'] as Map<String, dynamic>),
                const SizedBox(height: 12),
                Segments([tw('Адамдар', 'Люди'), tw('Тапсырма ${_l('tasks').where((t) => t['done'] != true).length}', 'Задачи ${_l('tasks').where((t) => t['done'] != true).length}')], _tab, (i) => setState(() => _tab = i)),
                const SizedBox(height: 12),
                if (_tab == 0) _people() else ..._tasks(),
              ]),
            ),
    );
  }

  Widget _counts(Map<String, dynamic> c) {
    Widget x(String k, String n, [Color? clr]) => Expanded(
          child: Column(children: [
            Text('${c[k]}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: (c[k] as num) > 0 ? clr : null)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: const TextStyle(fontSize: 12, color: Colors.black54))),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Row(children: [
          x('on', tw('жұмыста', 'на работе'), kGreen),
          x('away', tw('қазір сыртта', 'сейчас вне'), _stClr['away']),
          x('late', tw('кешікті', 'опоздали'), _stClr['miss']),
          x('none', tw('келмеді', 'не пришли')),
        ]),
      ),
    );
  }

  Widget _people() {
    final l = _l('people');
    if (l.isEmpty) return SizedBox(height: 240, child: EmptyBox(Icons.groups_outlined, tw('Адам жоқ', 'Нет людей')));
    const ord = {'away': 0, 'on': 1, 'miss': 2, 'out': 3, 'none': 4};
    final s = [...l]..sort((a, b) => ord[a['st']]!.compareTo(ord[b['st']]!));
    return Card(
      child: Column(children: [
        for (var i = 0; i < s.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFEDEFEC)),
          _person(s[i]),
        ],
      ]),
    );
  }

  Widget _person(Map<String, dynamic> p) {
    final st = '${p['st']}';
    final name = {
      'on': tw('жұмыста', 'на работе'),
      'away': tw('сыртта', 'вне зоны'),
      'out': tw('кетті', 'ушёл'),
      'miss': tw('кетуін белгілемеді', 'уход не отмечен'),
      'none': tw('келмеді', 'не пришёл'),
    }[st]!;
    final info = <String>[
      if ((p['in'] as num) > 0) '${hm((p['in'] as num).toInt())} – ${(p['out'] as num) > 0 ? hm((p['out'] as num).toInt()) : '...'}',
      if ((p['min'] as num) > 0) dur((p['min'] as num).toInt()),
      if ((p['away'] as num) > 0) tw('сыртта ${dur((p['away'] as num).toInt())}', 'вне зоны ${dur((p['away'] as num).toInt())}'),
    ].join(' · ');
    return InkWell(
      onTap: () => _add('u:${p['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text('${p['role']}', style: const TextStyle(fontSize: 13, color: Colors.black54)),
              if (info.isNotEmpty) Text(info, style: const TextStyle(fontSize: 13)),
              if ((p['late'] as num) > 0) Text(tw('${dur((p['late'] as num).toInt())} кешікті', 'опоздал на ${dur((p['late'] as num).toInt())}'), style: TextStyle(fontSize: 13, color: _stClr['miss'])),
            ]),
          ),
          Tag(name, _stClr[st]!),
        ]),
      ),
    );
  }

  List<Widget> _tasks() {
    final l = _l('tasks');
    return [
      FilledButton.icon(onPressed: () => _add(), icon: const Icon(Icons.add), label: Text(tw('Тапсырма беру', 'Дать задачу'))),
      if (l.isEmpty) SizedBox(height: 240, child: EmptyBox(Icons.task_alt, tw('Бүгінге тапсырма жоқ', 'На сегодня задач нет'))),
      for (final t in l) ...[
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(t['done'] == true ? Icons.check_circle : Icons.radio_button_unchecked, color: t['done'] == true ? kGreen : Colors.black38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t['title']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(
                      [
                        '${t['who']}'.isEmpty ? tw('Бәріне', 'Всем') : '${t['who']}',
                        if (t['rep'] == 'd') tw('күн сайын', 'каждый день'),
                        if (t['rep'] == 'w') tw('апта сайын', 'каждую неделю'),
                        if ('${t['till']}'.isNotEmpty) tw('${t['till']}-ге дейін', 'до ${t['till']}'),
                      ].join(' · '),
                      style: const TextStyle(fontSize: 13, color: Colors.black54)),
                  if (t['done'] == true)
                    Text('${t['done_by']}, ${hm((t['done_at'] as num).toInt())}${'${t['done_note']}'.isEmpty ? '' : ' · ${t['done_note']}'}', style: const TextStyle(fontSize: 13, color: kGreen))
                  else if (t['late'] == true)
                    Text(tw('Мерзімі өтті', 'Срок прошёл'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _stClr['miss'])),
                ]),
              ),
              IconButton(onPressed: () => _del(t), icon: const Icon(Icons.close, size: 20, color: Colors.black45), tooltip: tw('Алып тастау', 'Убрать')),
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
    final groups = List<Map<String, dynamic>>.from(widget.d['groups'] as List);
    final people = List<Map<String, dynamic>>.from(widget.d['people'] as List);
    return SheetBox(title: tw('Тапсырма беру', 'Дать задачу'), children: [
      TextField(controller: _title, maxLength: 200, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: tw('Не істеу керек', 'Что сделать'), counterText: '')),
      const SizedBox(height: 10),
      TextField(controller: _note, maxLines: 2, minLines: 1, decoration: InputDecoration(labelText: tw('Толығырақ (міндетті емес)', 'Подробнее (необязательно)'))),
      const SizedBox(height: 10),
      DropdownButtonFormField<String>(
        initialValue: _who,
        isExpanded: true,
        decoration: InputDecoration(labelText: tw('Кімге', 'Кому')),
        items: [
          if (widget.d['all'] == true) DropdownMenuItem(value: '', child: Text(tw('Бәріне (біреуі орындаса жеткілікті)', 'Всем (достаточно одного)'), overflow: TextOverflow.ellipsis)),
          for (final g in groups) DropdownMenuItem(value: 'p:${g['k']}', child: Text(tw('${g['name']} · бәріне', '${g['name']} · всем'), overflow: TextOverflow.ellipsis)),
          for (final p in people) DropdownMenuItem(value: 'u:${p['id']}', child: Text('${p['name']} · ${p['role']}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _who = v),
      ),
      const SizedBox(height: 12),
      Segments([tw('Бір рет', 'Один раз'), tw('Күн сайын', 'Каждый день'), tw('Апта сайын', 'Каждую неделю')], _rep, (i) => setState(() => _rep = i)),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            icon: const Icon(Icons.calendar_month_outlined, size: 20),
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
            icon: const Icon(Icons.schedule, size: 20),
            label: Text(_till.isEmpty ? tw('Уақытсыз', 'Без времени') : tw('$_till-ге дейін', 'до $_till')),
            onPressed: () async {
              final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 18, minute: 0), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!));
              setState(() => _till = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
            },
          ),
        ),
      ]),
      if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, style: const TextStyle(color: Color(0xFFC93A3A)))),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy || _who == null || _title.text.trim().isEmpty ? null : _save, child: Text(tw('Беру', 'Дать'))),
    ]);
  }
}
