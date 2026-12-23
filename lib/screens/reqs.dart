import 'package:flutter/material.dart';

import '../api.dart';
import '../look.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'tabel.dart';

String reqName(String k) => switch (k) {
      'off' => tw('Демалыс', 'Выходной', 'Day off', 'Dam olish', 'Дем алыш'),
      'vac' => tw('Отпуск', 'Отпуск', 'Vacation', 'Ta’til', 'Отпуск'),
      'sick' => tw('Ауырып қалдым', 'Заболел', 'Sick', 'Kasal bo‘ldim', 'Ооруп калдым'),
      'leave' => tw('Сұрану', 'Отпроситься', 'Ask to leave', 'Ruxsat so‘rash', 'Суранып кетүү'),
      'fix' => tw('Белгілеуді ұмыттым', 'Забыл отметиться', 'Forgot to mark', 'Belgilashni unutdim', 'Белгилөөнү унуттум'),
      _ => tw('Басқа өтініш', 'Другая заявка', 'Other request', 'Boshqa ariza', 'Башка арыз'),
    };

const _icons = {'off': Fal.calendarCheck, 'vac': Fal.sun, 'sick': Fal.heart, 'leave': Fal.walking, 'fix': Fal.clock, 'other': Fal.commentAltLines};

String _days(Map<String, dynamic> r) {
  final a = DateTime.parse('${r['day']}'), b = DateTime.parse('${r['till']}');
  final n = b.difference(a).inDays + 1;
  return n <= 1 ? '${dayMonth(a)}, ${wdFull(a).toLowerCase()}' : '${dayMonth(a)} – ${dayMonth(b)} (${tw('$n күн', 'дней: $n', 'days: $n', '$n kun', '$n күн')})';
}

/// Өтініштер: жұмысшы сұранады, Директор рұқсат береді. Рұқсат берілсе, күні календарға өзі түседі (berik_adm: tabel::req_*)
class ReqsScreen extends StatefulWidget {
  const ReqsScreen({super.key});
  @override
  State<ReqsScreen> createState() => _ReqsScreenState();
}

class _ReqsScreenState extends State<ReqsScreen> {
  Map<String, dynamic>? _d;
  Object? _err;
  int _seen = Notifier.i.counts['req'] ?? 0;
  int _busy = 0;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_poll);
  }

  @override
  void dispose() {
    Notifier.i.removeListener(_poll);
    super.dispose();
  }

  void _poll() {
    final n = Notifier.i.counts['req'] ?? 0;
    if (n == _seen) return;
    _seen = n;
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.i.get('reqs');
      if (!mounted) return;
      setState(() {
        _d = d;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  Future<void> _post(String a, Map<String, dynamic> b) async {
    setState(() => _busy = (b['id'] as num).toInt());
    try {
      await Api.i.post(a, b);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    if (!mounted) return;
    setState(() => _busy = 0);
    await _load();
    Notifier.i.poke();
  }

  Future<void> _no(Map<String, dynamic> r) async {
    final note = await showSheet<String>(context, (_) => const _NoSheet());
    if (note != null) await _post('req_set', {'id': r['id'], 'yes': false, 'note': note});
  }

  Future<void> _add() async {
    final kind = await showSheet<String>(
      context,
      (ctx) => Padding(
        padding: EdgeInsets.only(bottom: 12 + MediaQuery.paddingOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: Text(tw('Не сұрайсыз?', 'Что нужно?', 'What do you need?', 'Nima so‘raysiz?', 'Эмне сурайсыз?'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600))),
            for (final k in _icons.keys) SheetRow(icon: _icons[k], text: reqName(k), sub: _hint(k), onTap: () => Navigator.pop(ctx, k)),
          ]),
        ),
      ),
    );
    if (kind == null || !mounted) return;
    final ok = await showSheet<bool>(context, (_) => _ReqForm(kind: kind, today: '${_d!['day']}'));
    if (ok == true) await _load();
  }

  static String _hint(String k) => switch (k) {
        'off' => tw('Бір не бірнеше күн', 'Один или несколько дней', 'One or several days', 'Bir yoki bir necha kun', 'Бир же бир нече күн'),
        'vac' => tw('Қай күннен қай күнге дейін', 'С какого по какое число', 'From which day to which', 'Qaysi kundan qaysi kungacha', 'Кайсы күндөн кайсы күнгө чейин'),
        'leave' => tw('Ерте кету не бір күн келмеу', 'Уйти раньше или не прийти один день', 'Leave early or miss one day', 'Erta ketish yoki bir kun kelmaslik', 'Эрте кетүү же бир күн келбөө'),
        'fix' => tw('Келген және кеткен уақытын жазасыз', 'Укажете время прихода и ухода', 'You enter arrival and leaving times', 'Kelgan va ketgan vaqtni yozasiz', 'Келген жана кеткен убакытты жазасыз'),
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    final d = _d, boss = d?['boss'] == true;
    final l = d == null ? const <Map<String, dynamic>>[] : List<Map<String, dynamic>>.from(d['list'] as List);
    final wait = l.where((r) => r['st'] == 0).toList(), old = l.where((r) => r['st'] != 0).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tw('Өтініштер', 'Заявки', 'Requests', 'Arizalar', 'Арыздар'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: listPad(context), children: [
                if (!boss) ...[
                  FilledButton.icon(onPressed: _add, icon: const Ico(Far.plus, size: 17, color: Colors.white), label: Text(tw('Өтініш жіберу', 'Отправить заявку', 'Send a request', 'Ariza yuborish', 'Арыз жөнөтүү'))),
                  const SizedBox(height: 12),
                ],
                if (l.isEmpty) EmptyBox(Fal.inbox, boss ? tw('Өтініш жоқ. Жұмысшылар демалыс, отпуск сұраса, осы жерге түседі', 'Заявок нет. Просьбы сотрудников о выходных и отпусках появятся здесь', 'No requests. Staff requests for days off and vacation will appear here', 'Ariza yo‘q. Xodimlar dam olish, ta’til so‘rasa, shu yerga tushadi', 'Арыз жок. Кызматкерлер дем алыш, отпуск сураса, ушул жерге түшөт') : tw('Әзірге өтінішіңіз жоқ', 'У вас пока нет заявок', 'You have no requests yet', 'Hozircha arizangiz yo‘q', 'Азырынча арызыңыз жок')),
                if (boss && wait.isEmpty && old.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 12), child: Text(tw('Жауап күтіп тұрған өтініш жоқ', 'Нет заявок, ждущих ответа', 'No requests are waiting', 'Javob kutayotgan ariza yo‘q', 'Жооп күткөн арыз жок'), style: TextStyle(color: kMuted))),
                for (final r in wait) Padding(padding: const EdgeInsets.only(bottom: 10), child: _card(r, boss)),
                if (old.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 8), child: Text(tw('Жауап берілген', 'С ответом', 'Answered', 'Javob berilgan', 'Жооп берилген'), style: TextStyle(fontSize: 13, color: kMuted))),
                for (final r in old) Padding(padding: const EdgeInsets.only(bottom: 10), child: _card(r, boss)),
              ]),
            ),
    );
  }

  Widget _card(Map<String, dynamic> r, bool boss) {
    final st = (r['st'] as num).toInt(), k = '${r['kind']}', busy = _busy == r['id'];
    final (name, clr) = switch (st) {
      0 => (tw('Күтуде', 'Ожидает', 'Waiting', 'Kutilmoqda', 'Күтүүдө'), kAmber),
      1 => (tw('Рұқсат', 'Одобрено', 'Approved', 'Ruxsat', 'Уруксат'), kGreenT),
      _ => (tw('Бас тартылды', 'Отказано', 'Declined', 'Rad etildi', 'Баш тартылды'), kRed),
    };
    final time = [
      if (k == 'fix') '${r['in']} – ${r['out']}',
      if (k == 'leave') '${r['out']}'.isEmpty ? tw('бір күн келмейді', 'весь день', 'the whole day', 'bir kun kelmaydi', 'бир күн келбейт') : tw('сағат ${r['out']}-де кетеді', 'уйдёт в ${r['out']}', 'leaves at ${r['out']}', 'soat ${r['out']} da ketadi', 'саат ${r['out']} кетет'),
    ].join();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(12)), child: Center(child: Ico(_icons[k] ?? Fal.commentAltLines, size: 18, color: kGreenH))),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: boss ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PersonScreen(id: (r['u'] as num).toInt(), name: '${r['name']}'))) : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (boss) Text('${r['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  if (boss && '${r['role']}'.isNotEmpty) Text(roleName(r['role']), style: TextStyle(fontSize: 13, color: kMuted)),
                  Text(reqName(k), style: TextStyle(fontSize: boss ? 15 : 16, fontWeight: FontWeight.w600)),
                  Text(_days(r), style: TextStyle(fontSize: 14, color: kText2)),
                  if (time.isNotEmpty) Text(time, style: TextStyle(fontSize: 14, color: kText2)),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            Tag(name, clr),
          ]),
          if ('${r['note']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${r['note']}', style: const TextStyle(fontSize: 15, height: 1.35))),
          if ('${r['by_note']}'.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(12)),
              child: Text('${'${r['by']}'.isEmpty ? '' : '${r['by']}: '}${r['by_note']}', style: const TextStyle(fontSize: 14, height: 1.35)),
            ),
          if (st == 0 && boss) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: kRed), onPressed: busy ? null : () => _no(r), child: FittedBox(child: Text(tw('Бас тарту', 'Отказать', 'Decline', 'Rad etish', 'Баш тартуу'))))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: busy ? null : () => _post('req_set', {'id': r['id'], 'yes': true, 'note': ''}), child: FittedBox(child: Text(tw('Рұқсат беру', 'Разрешить', 'Approve', 'Ruxsat berish', 'Уруксат берүү'))))),
            ]),
          ],
          if (st == 0 && !boss) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: busy ? null : () => _post('req_del', {'id': r['id']}), child: Text(tw('Қайтып алу', 'Отозвать', 'Take back', 'Qaytarib olish', 'Кайтарып алуу'))),
          ],
        ]),
      ),
    );
  }
}

class _NoSheet extends StatefulWidget {
  const _NoSheet();
  @override
  State<_NoSheet> createState() => _NoSheetState();
}

class _NoSheetState extends State<_NoSheet> {
  final _t = TextEditingController();
  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SheetBox(title: tw('Бас тарту', 'Отказать', 'Decline', 'Rad etish', 'Баш тартуу'), children: [
        TextField(controller: _t, maxLines: 3, minLines: 1, maxLength: 300, decoration: InputDecoration(labelText: tw('Себебі (жұмысшы көреді)', 'Причина (увидит сотрудник)', 'Reason (the employee sees it)', 'Sababi (xodim ko‘radi)', 'Себеби (кызматкер көрөт)'), counterText: '')),
        const SizedBox(height: 16),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: kDanger), onPressed: () => Navigator.pop(context, _t.text.trim()), child: Text(tw('Бас тарту', 'Отказать', 'Decline', 'Rad etish', 'Баш тартуу'))),
      ]);
}

class _ReqForm extends StatefulWidget {
  final String kind, today;
  const _ReqForm({required this.kind, required this.today});
  @override
  State<_ReqForm> createState() => _ReqFormState();
}

class _ReqFormState extends State<_ReqForm> {
  final _note = TextEditingController();
  late String _a = widget.today, _b = widget.today;
  String _in = '', _out = '';
  bool _busy = false;
  String? _err;
  bool get _range => const ['off', 'vac', 'sick'].contains(widget.kind);
  bool get _fix => widget.kind == 'fix';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(bool end) async {
    final t = DateTime.parse(widget.today), a = DateTime.parse(_a);
    final d = await showDatePicker(
        context: context, initialDate: end ? DateTime.parse(_b) : a, firstDate: end ? a : t.subtract(const Duration(days: 30)), lastDate: _fix ? t : (end ? a.add(const Duration(days: 61)) : t.add(const Duration(days: 300))));
    if (d == null) return;
    setState(() {
      end ? _b = ymd(d) : _a = ymd(d);
      // Басталуы ауысса, аяғы одан бұрын да, 62 күннен әрі де қалмайды
      if (_b.compareTo(_a) < 0 || DateTime.parse(_b).difference(DateTime.parse(_a)).inDays > 61) _b = _a;
    });
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await Api.i.post('req_add', {'kind': widget.kind, 'day': _a, 'till': _range ? _b : _a, 'in': _in, 'out': _out, 'note': _note.text.trim()});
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

  Widget _date(String label, String v, bool end) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10)),
        icon: const Ico(Far.calendarAlt, size: 18),
        label: FittedBox(child: Text('$label ${dmy(v)}'.trim())),
        onPressed: () => _pick(end),
      );

  @override
  Widget build(BuildContext context) => SheetBox(title: reqName(widget.kind), children: [
        if (_range)
          Row(children: [
            Expanded(child: _date(tw('Басы', 'С', 'From', 'Boshi', 'Башы'), _a, false)),
            const SizedBox(width: 10),
            Expanded(child: _date(tw('Аяғы', 'По', 'To', 'Oxiri', 'Аягы'), _b, true)),
          ])
        else
          _date('', _a, false),
        if (_fix) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TimeBtn(tw('Келдім', 'Пришёл', 'Arrived', 'Keldim', 'Келдим'), _in, (v) => setState(() => _in = v))),
            const SizedBox(width: 10),
            Expanded(child: TimeBtn(tw('Кеттім', 'Ушёл', 'Left', 'Ketdim', 'Кеттим'), _out, (v) => setState(() => _out = v))),
          ]),
        ],
        if (widget.kind == 'leave') ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Pick(tw('Бір күн келмеймін', 'Не приду весь день', 'Off all day', 'Bir kun kelmayman', 'Бир күн келбейм'), _out.isEmpty, () => setState(() => _out = ''))),
            const SizedBox(width: 10),
            Expanded(child: TimeBtn(tw('Кететінім', 'Уйду в', 'Leaving at', 'Ketishim', 'Кетерим'), _out, (v) => setState(() => _out = v))),
          ]),
        ],
        const SizedBox(height: 10),
        TextField(
          controller: _note,
          maxLines: 4,
          minLines: 2,
          maxLength: 500,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: widget.kind == 'other' ? tw('Өтінішіңіз', 'Ваша заявка', 'Your request', 'Arizangiz', 'Арызыңыз') : tw('Себебі (міндетті емес)', 'Причина (необязательно)', 'Reason (optional)', 'Sababi (ixtiyoriy)', 'Себеби (милдеттүү эмес)'), counterText: '', alignLabelWithHint: true),
        ),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, style: TextStyle(color: kRed))),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy || (_fix && (_in.isEmpty || _out.isEmpty)) || (widget.kind == 'other' && _note.text.trim().isEmpty) ? null : _send, child: Text(tw('Жіберу', 'Отправить', 'Send', 'Yuborish', 'Жөнөтүү'))),
      ]);
}
