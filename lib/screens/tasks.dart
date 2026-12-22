import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';

/// Бүгінгі тапсырмалар: Бастық админкада береді (Жалақы ▸ Тапсырма), жұмысшы осында белгілейді
class TasksScreen extends StatefulWidget {
  final bool active;
  final void Function(int left) onLeft;
  const TasksScreen({super.key, required this.active, required this.onLeft});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  List<Map<String, dynamic>>? _list;
  Object? _err;
  int _busy = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TasksScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.i.get('tasks');
      if (!mounted) return;
      setState(() {
        _list = List<Map<String, dynamic>>.from(d['tasks'] as List);
        _err = null;
      });
      widget.onLeft(_list!.where((t) => t['done'] != true).length);
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  Future<void> _set(Map<String, dynamic> t, {String note = '', bool undo = false}) async {
    if (_busy != 0) return;
    setState(() => _busy = (t['id'] as num).toInt());
    try {
      await Api.i.post('task_done', {'id': t['id'], 'note': note, if (undo) 'undo': true});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    await _load();
    if (mounted) setState(() => _busy = 0);
  }

  Future<void> _done(Map<String, dynamic> t) async {
    final c = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${t['title']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(controller: c, maxLength: 300, decoration: InputDecoration(hintText: tw('Жазба (міндетті емес)', 'Комментарий (необязательно)'))),
            const SizedBox(height: 8),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tw('Орындалды', 'Выполнено'), style: const TextStyle(fontSize: 16))),
          ]),
        ),
      ),
    );
    if (ok == true) await _set(t, note: c.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l = _list;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Тапсырма', 'Задачи'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: l == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : TextButton(onPressed: _load, child: Text('${errText(_err!)}\n${tw('Қайталау', 'Повторить')}', textAlign: TextAlign.center)))
          : RefreshIndicator(
              onRefresh: _load,
              child: l.isEmpty
                  ? ListView(children: [
                      const SizedBox(height: 120),
                      const Icon(Icons.task_alt, size: 56, color: Colors.black26),
                      const SizedBox(height: 8),
                      Center(child: Text(tw('Бүгінге тапсырма жоқ', 'На сегодня задач нет'), style: const TextStyle(color: Colors.black45))),
                    ])
                  : ListView.separated(
                      padding: listPad(context),
                      itemCount: l.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _card(l[i]),
                    ),
            ),
    );
  }

  Widget _card(Map<String, dynamic> t) {
    final done = t['done'] == true;
    final mine = t['done_me'] == true;
    final sub = <String>[
      if ('${t['till']}'.isNotEmpty) tw('${t['till']}-ге дейін', 'до ${t['till']}'),
      if (t['rep'] == 'd') tw('күн сайын', 'каждый день'),
      if (t['rep'] == 'w') tw('апта сайын', 'каждую неделю'),
      if (t['all'] == true) tw('ортақ, біреуі орындаса жеткілікті', 'общая, достаточно одного'),
    ].join(' · ');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: done ? null : () => _done(t),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _busy == t['id']
                ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, size: 26, color: done ? kGreen : Colors.black38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t['title']}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: done ? Colors.black45 : null)),
                if ('${t['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('${t['note']}')),
                if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(sub, style: const TextStyle(fontSize: 13, color: Colors.black54))),
                if (!done && t['late'] == true)
                  Padding(padding: const EdgeInsets.only(top: 3), child: Text(tw('Мерзімі өтті', 'Срок прошёл'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFC93A3A)))),
                if (done)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text('${mine ? tw('Сіз орындадыңыз', 'Выполнили вы') : t['done_by']}, ${hm((t['done_at'] as num).toInt())}${'${t['done_note']}'.isEmpty ? '' : ' · ${t['done_note']}'}',
                        style: const TextStyle(fontSize: 13, color: Colors.black54)),
                  ),
              ]),
            ),
            if (mine) TextButton(onPressed: () => _set(t, undo: true), child: Text(tw('Қайтару', 'Отменить'))),
          ]),
        ),
      ),
    );
  }
}
