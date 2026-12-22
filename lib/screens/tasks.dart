import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../shift.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';

/// Бүгінгі тапсырмалар: Бастық админкада береді (Жалақы ▸ Тапсырма), жұмысшы осында белгілейді
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  Map<String, dynamic>? _d;
  int _tab = 0;
  int _left = 0;
  Object? _err;
  int _busy = 0;

  @override
  void initState() {
    super.initState();
    _left = Shift.i.tasksLeft;
    _load();
    Shift.i.addListener(_changed);
  }

  @override
  void dispose() {
    Shift.i.removeListener(_changed);
    super.dispose();
  }

  /// Бастық жаңа тапсырма берсе, тізім өзі жаңарады
  void _changed() {
    if (Shift.i.tasksLeft == _left) return;
    _left = Shift.i.tasksLeft;
    _load();
  }

  List<Map<String, dynamic>> _l(String k) => List<Map<String, dynamic>>.from(_d?[k] as List? ?? []);

  Future<void> _load() async {
    try {
      final d = await Api.i.get('tasks');
      if (!mounted) return;
      setState(() {
        _d = d;
        _err = null;
      });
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
    unawaited(Shift.i.load());
    if (mounted) setState(() => _busy = 0);
  }

  Future<void> _done(Map<String, dynamic> t) async {
    final c = TextEditingController();
    final ok = await showSheet<bool>(
      context,
      (ctx) => SheetBox(title: '${t['title']}', children: [
        TextField(controller: c, maxLength: 300, decoration: InputDecoration(hintText: tw('Жазба (міндетті емес)', 'Комментарий (необязательно)'))),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tw('Орындалды', 'Выполнено'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
    if (ok == true) await _set(t, note: c.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final today = _l('tasks');
    final todo = today.where((t) => t['done'] != true).toList(), next = _l('next');
    final done = [...today.where((t) => t['done'] == true), ..._l('past')];
    final l = [todo, next, done][_tab];
    return Scaffold(
      appBar: AppBar(title: Text(tw('Тапсырма', 'Задачи'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: _d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: SubMenu([(tw('Бүгін', 'Сегодня'), todo.length), (tw('Алда', 'Впереди'), next.length), (tw('Біткен', 'Готово'), 0)], _tab, (i) => setState(() => _tab = i)),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: l.isEmpty
                      ? ListView(children: [
                          SizedBox(
                            height: 320,
                            child: EmptyBox(Icons.task_alt,
                                [tw('Бүгінге тапсырма жоқ', 'На сегодня задач нет'), tw('Алда тапсырма жоқ', 'Впереди задач нет'), tw('Біткен тапсырма жоқ', 'Готовых задач нет')][_tab]),
                          )
                        ])
                      : ListView.separated(
                          padding: listPad(context),
                          itemCount: l.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) => _card(l[i]),
                        ),
                ),
              ),
            ]),
    );
  }

  Widget _card(Map<String, dynamic> t) {
    final done = t['done'] == true;
    final mine = t['done_me'] == true;
    final day = '${t['day'] ?? ''}'; // алдағы және өткен күндікінде ғана
    final sub = <String>[
      if (day.length == 10) '${day.substring(8)}.${day.substring(5, 7)}',
      if ('${t['till']}'.isNotEmpty) tw('${t['till']}-ге дейін', 'до ${t['till']}'),
      if (t['rep'] == 'd') tw('күн сайын', 'каждый день'),
      if (t['rep'] == 'w') tw('апта сайын', 'каждую неделю'),
      if (t['all'] == true) tw('ортақ, біреуі орындаса жеткілікті', 'общая, достаточно одного'),
    ].join(' · ');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: done || day.isNotEmpty ? null : () => _done(t),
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
                  Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(tw('Мерзімі өтті', 'Срок прошёл'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFC93A3A)))),
                if (done)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text('${mine ? tw('Сіз орындадыңыз', 'Выполнили вы') : t['done_by']}, ${hm((t['done_at'] as num).toInt())}${'${t['done_note']}'.isEmpty ? '' : ' · ${t['done_note']}'}',
                        style: const TextStyle(fontSize: 13, color: Colors.black54)),
                  ),
              ]),
            ),
            if (mine && day.isEmpty) TextButton(onPressed: () => _set(t, undo: true), child: Text(tw('Қайтару', 'Отменить'))),
          ]),
        ),
      ),
    );
  }
}
