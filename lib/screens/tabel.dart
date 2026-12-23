import 'package:flutter/material.dart';

import '../api.dart';
import '../look.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'pay.dart';
import 'team.dart';

int _i(Object? v) => (v as num? ?? 0).toInt();

/// Күн түрлерінің атауы мен түсі, вебтегідей (berik_adm: assets/js/tabel.js, assets/css/att.css .tb_*)
String stName(String s) => switch (s) {
      'ok' => tw('Уақытында', 'Вовремя', 'On time', 'Vaqtida', 'Убагында'),
      'late' => tw('Кешікті', 'Опоздал', 'Late', 'Kechikdi', 'Кечикти'),
      'shift' => tw('Сменада белгіленген', 'Отмечен в смене', 'Marked in the shift', 'Smenada belgilangan', 'Сменада белгиленген'),
      'miss' => tw('Келмеді', 'Не пришёл', 'Absent', 'Kelmadi', 'Келген жок'),
      'off' => tw('Демалыс', 'Выходной', 'Day off', 'Dam olish', 'Дем алыш'),
      'vac' => tw('Отпуск', 'Отпуск', 'Vacation', 'Ta’til', 'Отпуск'),
      'sick' => tw('Ауырды', 'Болел', 'Sick', 'Kasal', 'Ооруду'),
      'leave' => tw('Сұранған', 'Отпросился', 'Excused', 'Ruxsat olgan', 'Суранган'),
      'now' => tw('Әлі белгілемеген', 'Ещё не отметился', 'Not marked yet', 'Hali belgilamagan', 'Али белгилей элек'),
      'next' => tw('Жұмыс күні', 'Рабочий день', 'Work day', 'Ish kuni', 'Жумуш күнү'),
      _ => tw('Белгі жоқ', 'Нет отметки', 'No mark', 'Belgi yo‘q', 'Белги жок'),
    };

(Color, Color) stColors(String s) {
  Color m(int l, int d) => Color.lerp(Color(l), Color(d), Look.i.k)!;
  return switch (s) {
    'ok' || 'shift' => (m(0xFFDFF4E9, 0xFF14382A), m(0xFF08794B, 0xFF4FD79B)),
    'late' => (m(0xFFFFEDCF, 0xFF3F2F12), m(0xFF8A5200, 0xFFF3BD6B)),
    'miss' => (m(0xFFFBDFDF, 0xFF442021), m(0xFFB42B2B, 0xFFFF8F88)),
    'off' => (m(0xFFE9ECE8, 0xFF2A322D), m(0xFF545A56, 0xFFB4BCB7)),
    'vac' => (m(0xFFDCECFB, 0xFF183249), m(0xFF1D5F96, 0xFF83C1F1)),
    'sick' => (m(0xFFECE3FA, 0xFF33274A), m(0xFF6A3FA8, 0xFFC3A4F2)),
    'leave' => (m(0xFFF6E6D8, 0xFF3D2A1B), m(0xFF8A4B1C, 0xFFE9AE82)),
    _ => (kTrack, kMuted),
  };
}

/// Ай ауыстырғыш ‹ ›
class MonthNav extends StatelessWidget {
  final String m;
  final bool next;
  final ValueChanged<String> onTap;
  const MonthNav({super.key, required this.m, this.next = true, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = DateTime.parse('$m-01');
    String to(int n) => ymd(DateTime(d.year, d.month + n)).substring(0, 7);
    return Row(children: [
      IconBtn(Far.chevronLeft, tw('Алдыңғы ай', 'Предыдущий месяц', 'Previous month', 'Oldingi oy', 'Мурунку ай'), () => onTap(to(-1)), bg: kCard, line: kLine),
      Expanded(child: Text(monthYear(d), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
      Opacity(opacity: next ? 1 : .35, child: IconBtn(Far.chevronRight, tw('Келесі ай', 'Следующий месяц', 'Next month', 'Keyingi oy', 'Кийинки ай'), next ? () => onTap(to(1)) : null, bg: kCard, line: kLine)),
    ]);
  }
}

/// Таңдау батырмасы (күн түрі, апта күні, ауысым)
class Pick extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback? onTap;
  const Pick(this.text, this.on, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? kGreenBg : kCard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: on ? kGreen : kLine)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? kGreenInk : kInk)))),
            ),
          ),
        ),
      );
}

/// 24 сағаттық уақыт таңдау
Future<String?> pickTime(BuildContext context, String now) async {
  final p = now.split(':');
  final t = await showTimePicker(
      context: context, initialTime: p.length == 2 ? TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])) : const TimeOfDay(hour: 9, minute: 0), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!));
  return t == null ? null : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class TimeBtn extends StatelessWidget {
  final String label, value;
  final ValueChanged<String> onPick;
  const TimeBtn(this.label, this.value, this.onPick, {super.key});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 10)),
        icon: const Ico(Far.clock, size: 18),
        label: FittedBox(child: Text(value.isEmpty ? label : '$label $value')),
        onPressed: () async {
          final v = await pickTime(context, value);
          if (v != null) onPick(v);
        },
      );
}

/// Адамның айлық календары. Жұмысшы өзінікін көреді, Директор кез келген адамдікін өзгертеді
class TabelView extends StatefulWidget {
  /// null = өзім
  final int? u;

  /// Бірден ашық тұратын күн
  final bool openToday;

  /// Ай ауысқанда үстіне шығатын қорытынды (жұмысшы беті)
  final List<Widget> Function(Map<String, dynamic> d, Future<void> Function() reload)? head;
  const TabelView({super.key, this.u, this.openToday = false, this.head});

  @override
  State<TabelView> createState() => TabelViewState();
}

class TabelViewState extends State<TabelView> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _m = '';
  String? _day;
  bool _busy = false, _first = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final m = _m;
    setState(() => _busy = true);
    try {
      final d = await Api.i.get('tabel', {if (widget.u != null) 'u': '${widget.u}', if (m.isNotEmpty) 'm': m});
      if (!mounted || m != _m) return;
      setState(() {
        if (_first && widget.openToday) _day = '${d['day']}';
        _first = false;
        _d = d;
        _err = null;
        _busy = false;
      });
    } catch (e) {
      if (mounted && m == _m) {
        setState(() {
          _err = e;
          _busy = false;
        });
      }
    }
  }

  Future<void> _set(String a, Map<String, dynamic> body) async {
    setState(() => _busy = true);
    try {
      await Api.i.post(a, {'u': widget.u, ...body});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) return Padding(padding: const EdgeInsets.symmetric(vertical: 60), child: Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, load)));
    return AnimatedOpacity(
      opacity: _busy ? .55 : 1,
      duration: const Duration(milliseconds: 150),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MonthNav(
          m: '${d['m']}',
          onTap: (m) {
            _m = m;
            _day = null;
            load();
          },
        ),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: TextStyle(color: kRed))),
        const SizedBox(height: 12),
        ...?widget.head?.call(d, load),
        _sum(d['sum'] as Map<String, dynamic>, d['score']),
        const SizedBox(height: 12),
        _grid(d),
        const SizedBox(height: 12),
        AnimatedSize(duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: _dayBox(d)),
        if (d['edit'] == true && widget.u != null) ...[const SizedBox(height: 12), _rule(d)],
      ]),
    );
  }

  Widget _sum(Map<String, dynamic> s, Object? score) {
    Widget x(String v, String k, [Color? c]) => Expanded(
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: c))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(k, style: TextStyle(fontSize: 12, color: kMuted))),
          ])),
        );
    final late = _i(s['late']), miss = _i(s['miss']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Column(children: [
          Row(children: [
            x('${_i(s['work'])}', tw('күн келді', 'дней был', 'days present', 'kun keldi', 'күн келди'), kGreenT),
            x('$late', tw('рет кешікті', 'опозданий', 'times late', 'marta kechikdi', 'жолу кечикти'), late > 0 ? kAmber : null),
            x('$miss', tw('күн болмады', 'дней не был', 'days absent', 'kun bo‘lmadi', 'күн болгон жок'), miss > 0 ? kRed : null),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            x(dur(_i(s['min'])), tw('жұмыс уақыты', 'отработано', 'time worked', 'ish vaqti', 'жумуш убактысы')),
            x(late > 0 ? dur(_i(s['late_min'])) : '0', tw('барлық кешігуі', 'всего опоздания', 'total lateness', 'jami kechikish', 'жалпы кечигүү')),
            x(score == null ? '–' : '$score%', tw('тәртібі', 'дисциплина', 'attendance', 'intizom', 'тартиби'), score == null ? null : scoreColor(_i(score))),
          ]),
        ]),
      ),
    );
  }

  Widget _grid(Map<String, dynamic> d) {
    final f = DateTime.parse('${d['m']}-01');
    final days = List<Map<String, dynamic>>.from(d['days'] as List);
    final cells = <Widget?>[for (var i = 1; i < f.weekday; i++) null, for (final x in days) _cell(x, '${d['day']}')];
    while (cells.length % 7 > 0) {
      cells.add(null);
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [for (var i = 0; i < 7; i++) Expanded(child: Text(wdShort(DateTime(2024, 1, i + 1)), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: kMuted)))]),
          for (var r = 0; r < cells.length; r += 7) ...[
            const SizedBox(height: 5),
            Row(children: [
              for (var j = r; j < r + 7; j++) ...[if (j > r) const SizedBox(width: 5), Expanded(child: cells[j] ?? const SizedBox(height: 50))],
            ]),
          ],
          const SizedBox(height: 14),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final s in const ['ok', 'late', 'miss', 'off', 'vac', 'sick', 'leave']) StTag(s)]),
        ]),
      ),
    );
  }

  Widget _cell(Map<String, dynamic> x, String today) {
    final (bg, fg) = stColors('${x['st']}');
    final day = '${x['d']}', l = x['l'] as List, on = day == _day;
    return Semantics(
      button: true,
      selected: on,
      label: '${dayMonth(DateTime.parse(day))}, ${stName('${x['st']}')}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _day = on ? null : day),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 50,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11), border: Border.all(width: 2, color: on ? kGreen : (day == today ? kMuted : bg))),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${int.parse(day.substring(8))}', style: TextStyle(fontSize: 16, height: 1.15, fontWeight: FontWeight.w600, color: fg)),
            if (l.isNotEmpty) FittedBox(fit: BoxFit.scaleDown, child: Text(hm(_i((l.first as Map)['in'])), style: TextStyle(fontSize: 11, height: 1.2, color: fg))),
          ]),
        ),
      ),
    );
  }

  Widget _dayBox(Map<String, dynamic> d) {
    final days = List<Map<String, dynamic>>.from(d['days'] as List);
    final x = days.where((x) => x['d'] == _day).firstOrNull;
    if (x == null) {
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(tw('Күнді бассаңыз, келген-кеткен уақыты шығады', 'Нажмите на день, чтобы увидеть приход и уход', 'Tap a day to see arrival and leaving times', 'Kunni bossangiz, kelgan-ketgan vaqti chiqadi', 'Күндү бассаңыз, келген-кеткен убактысы чыгат'), style: TextStyle(fontSize: 13, color: kMuted)));
    }
    final l = List<Map<String, dynamic>>.from(x['l'] as List), edit = d['edit'] == true && widget.u != null;
    final late = _i(x['late']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('${dayMonth(DateTime.parse(_day!))}, ${wdFull(DateTime.parse(_day!)).toLowerCase()}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            StTag('${x['st']}', more: late > 0 ? ', ${dur(late)}' : ''),
          ]),
          if (l.isEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(tw('Келген-кеткені белгіленбеген', 'Приход и уход не отмечены', 'Arrival and leaving are not marked', 'Kelgan-ketgani belgilanmagan', 'Келген-кеткени белгиленген эмес'), style: TextStyle(fontSize: 14, color: kMuted))),
          for (final s in l) _session(s, _i(d['now']), edit),
          if (edit) ...[
            if (l.isEmpty && _day!.compareTo('${d['day']}') <= 0)
              Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton.icon(onPressed: () => _fix(null), icon: const Ico(Far.plus, size: 16), label: Text(tw('Уақытын жазу', 'Записать время', 'Enter the time', 'Vaqtini yozish', 'Убактысын жазуу')))),
            const SizedBox(height: 14),
            Text(tw('Бұл күні', 'Этот день', 'This day is', 'Bu kuni', 'Бул күнү'), style: TextStyle(fontSize: 13, color: kMuted)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in const ['', 'work', 'off', 'vac', 'sick', 'leave'])
                Pick(k == '' ? tw('Кесте бойынша', 'По графику', 'By schedule', 'Jadval bo‘yicha', 'График боюнча') : stName(k == 'work' ? 'next' : k), '${x['set']}' == k, _busy ? null : () => _set('tabel_set', {'day': _day, 'till': _day, 'v': k})),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _session(Map<String, dynamic> s, int now, bool edit) {
    final out = _i(s['out']), miss = s['miss'] == true;
    final outs = List<Map<String, dynamic>>.from(s['outs'] as List? ?? []);
    Widget row(IconData i, Color c, String a, String b) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Ico(i, size: 15, color: c),
            const SizedBox(width: 11),
            Expanded(child: Text(a, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            Text(b, style: TextStyle(fontSize: 14, color: kText2)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        row(Far.signIn, kGreenT, hm(_i(s['in'])), tw('келді', 'пришёл', 'arrived', 'keldi', 'келди')),
        for (final o in outs)
          row(Far.walking, kAmber, '${hm(_i(o['from']))} – ${_i(o['to']) > 0 ? hm(_i(o['to'])) : tw('әлі сыртта', 'ещё не вернулся', 'still outside', 'hali tashqarida', 'али сыртта')}',
              tw('сыртта ${dur(((_i(o['to']) > 0 ? _i(o['to']) : now) - _i(o['from'])) ~/ 60)}', 'вне места ${dur(((_i(o['to']) > 0 ? _i(o['to']) : now) - _i(o['from'])) ~/ 60)}', 'outside ${dur(((_i(o['to']) > 0 ? _i(o['to']) : now) - _i(o['from'])) ~/ 60)}', 'tashqarida ${dur(((_i(o['to']) > 0 ? _i(o['to']) : now) - _i(o['from'])) ~/ 60)}', 'сыртта ${dur(((_i(o['to']) > 0 ? _i(o['to']) : now) - _i(o['from'])) ~/ 60)}')),
        if (out > 0)
          row(Far.signOut, kText2, hm(out), tw('кетті', 'ушёл', 'left', 'ketdi', 'кетти'))
        else
          row(Far.signOut, miss ? kRed : kText2, miss ? tw('кетуі белгіленбеген', 'уход не отмечен', 'leaving not marked', 'ketishi belgilanmagan', 'кетиши белгиленген эмес') : tw('жұмыста', 'на работе', 'at work', 'ishda', 'жумушта'), ''),
        if (s['fix'] == true) Text(tw('Уақыты қолмен түзетілген', 'Время исправлено вручную', 'Time was corrected by hand', 'Vaqti qo‘lda tuzatilgan', 'Убактысы кол менен оңдолгон'), style: TextStyle(fontSize: 13, color: kMuted)),
        if (edit) Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton.icon(onPressed: () => _fix(s), icon: const Ico(Far.pen, size: 15), label: Text(tw('Уақытын түзету', 'Исправить время', 'Correct the time', 'Vaqtini tuzatish', 'Убактысын оңдоо')))),
      ]),
    );
  }

  Future<void> _fix(Map<String, dynamic>? s) async {
    final ok = await showSheet<bool>(context, (_) => _FixSheet(u: widget.u!, day: _day!, s: s));
    if (ok == true && mounted) await load();
  }

  /// Тұрақты демалыс: апта күндері не ауысым
  Widget _rule(Map<String, dynamic> d) {
    final r = '${d['rule'] ?? ''}';
    final w = int.tryParse(RegExp(r'^w:(\d+)$').firstMatch(r)?.group(1) ?? '') ?? 0;
    final c = RegExp(r'^c:(\d+/\d+):(.+)$').firstMatch(r);
    void set(String v) => _set('tabel_set', {'rule': v});
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tw('Демалыс кестесі', 'График выходных', 'Days off', 'Dam olish jadvali', 'Дем алыш графиги'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(tw('Апта сайын демалатын күндерін не ауысымын таңдаңыз. Демалыста кешігу де, келмеу де саналмайды', 'Выберите выходные по неделе или сменный график. В выходной опоздание и отсутствие не считаются', 'Choose weekly days off or a shift pattern. Lateness and absence are not counted on days off', 'Haftalik dam olish kunlarini yoki smenani tanlang. Dam olishda kechikish ham, kelmaslik ham hisoblanmaydi', 'Апталык дем алыш күндөрүн же сменаны тандаңыз. Дем алышта кечигүү да, келбөө да эсептелбейт'), style: TextStyle(fontSize: 13, height: 1.35, color: kMuted)),
          const SizedBox(height: 12),
          Row(children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _Wd(wdShort(DateTime(2024, 1, i + 1)), w & (1 << i) > 0, _busy
                    ? null
                    : () {
                        final n = w ^ (1 << i);
                        if (n == 127) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tw('Аптасына кемі бір жұмыс күні болу керек', 'Нужен хотя бы один рабочий день в неделю', 'At least one work day a week is needed', 'Haftada kamida bitta ish kuni bo‘lishi kerak', 'Аптасына кеминде бир жумуш күнү болушу керек'))));
                          return;
                        }
                        set(n == 0 ? '' : 'w:$n');
                      }),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in const ['2/2', '1/1', '3/3', '5/2', '6/1', '1/3']) Pick(x, c?.group(1) == x, _busy ? null : () => set('c:$x:${_day ?? d['day']}')),
          ]),
          if (c != null) ...[
            const SizedBox(height: 10),
            Text(
                tw('Есеп ${dmy(c.group(2)!)} күнінен басталады. Басқа күннен бастау үшін алдымен календардан сол күнді басып, ауысымды қайта таңдаңыз', 'Отсчёт с ${dmy(c.group(2)!)}. Чтобы начать с другого дня, нажмите его в календаре и выберите график снова', 'Counted from ${dmy(c.group(2)!)}. To start from another day, tap it in the calendar and choose the pattern again',
                    'Hisob ${dmy(c.group(2)!)} kunidan boshlanadi. Boshqa kundan boshlash uchun kalendarda o‘sha kunni bosib, smenani qayta tanlang', 'Эсеп ${dmy(c.group(2)!)} күнүнөн башталат. Башка күндөн баштоо үчүн календардан ошол күндү басып, сменаны кайра тандаңыз'),
                style: TextStyle(fontSize: 13, height: 1.35, color: kMuted)),
          ],
          if (r.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: OutlinedButton(onPressed: _busy ? null : () => set(''), child: Text(tw('Кестені алып тастау', 'Убрать график', 'Remove the schedule', 'Jadvalni olib tashlash', 'Графикти алып салуу')))),
        ]),
      ),
    );
  }
}

class _Wd extends StatelessWidget {
  final String text;
  final bool on;
  final VoidCallback? onTap;
  const _Wd(this.text, this.on, this.onTap);
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? kGreenBg : kCard,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: on ? kGreen : kLine)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: SizedBox(height: 44, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? kGreenInk : kInk))))),
          ),
        ),
      );
}

/// Күн түрінің белгісі
class StTag extends StatelessWidget {
  final String st, more;
  const StTag(this.st, {super.key, this.more = ''});
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = stColors(st);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text('${stName(st)}$more', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

Color scoreColor(int p) => p >= 85 ? kGreenT : (p >= 60 ? kAmber : kRed);

class _FixSheet extends StatefulWidget {
  final int u;
  final String day;
  final Map<String, dynamic>? s;
  const _FixSheet({required this.u, required this.day, this.s});
  @override
  State<_FixSheet> createState() => _FixSheetState();
}

class _FixSheetState extends State<_FixSheet> {
  late String _in = widget.s == null ? '' : hm(_i(widget.s!['in']));
  late String _out = widget.s == null || _i(widget.s!['out']) == 0 ? '' : hm(_i(widget.s!['out']));
  bool _busy = false;
  String? _err;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await Api.i.post('tabel_fix', {'id': widget.s?['id'] ?? 0, 'u': widget.u, 'day': widget.day, 'in': _in, 'out': _out});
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
  Widget build(BuildContext context) => SheetBox(title: '${tw('Уақытын түзету', 'Исправить время', 'Correct the time', 'Vaqtini tuzatish', 'Убактысын оңдоо')}, ${dayMonth(DateTime.parse(widget.day))}', children: [
        Row(children: [
          Expanded(child: TimeBtn(tw('Келді', 'Пришёл', 'Arrived', 'Keldi', 'Келди'), _in, (v) => setState(() => _in = v))),
          const SizedBox(width: 10),
          Expanded(child: TimeBtn(tw('Кетті', 'Ушёл', 'Left', 'Ketdi', 'Кетти'), _out, (v) => setState(() => _out = v))),
        ]),
        const SizedBox(height: 10),
        Text(tw('Таңғы 06:00-ге дейінгі уақыт сол жұмыс күнінің түніне жатады', 'Время до 06:00 утра относится к ночи этого рабочего дня', 'Time before 06:00 belongs to the night of this work day', 'Tonggi 06:00 gacha vaqt shu ish kunining kechasiga kiradi', 'Таңкы 06:00гө чейинки убакыт ошол жумуш күнүнүн түнүнө кирет'), style: TextStyle(fontSize: 13, color: kMuted)),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_err!, style: TextStyle(color: kRed))),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy || _in.isEmpty ? null : _save, child: Text(tw('Сақтау', 'Сохранить', 'Save', 'Saqlash', 'Сактоо'))),
      ]);
}

/// Жұмысшы беті: кім, айлық қорытындысы, жалақысы, календары (user 2026-12-23)
class PersonScreen extends StatefulWidget {
  final int id;
  final String name;
  const PersonScreen({super.key, required this.id, this.name = ''});

  @override
  State<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends State<PersonScreen> {
  final _key = GlobalKey<TabelViewState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name.isEmpty ? tw('Жұмысшы', 'Сотрудник', 'Employee', 'Xodim', 'Кызматкер') : widget.name)),
      body: RefreshIndicator(
        onRefresh: () async => _key.currentState?.load(),
        child: ListView(padding: listPad(context), children: [TabelView(key: _key, u: widget.id, openToday: true, head: (d, _) => _head(context, d))]),
      ),
    );
  }

  List<Widget> _head(BuildContext context, Map<String, dynamic> d) {
    final w = d['who'];
    if (w is! Map) return const [];
    final pay = w['pay'], phone = '${w['phone']}', since = '${w['since']}', start = '${d['start']}', courier = w['courier'] == true;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar('${w['name']}', img: '${w['img']}'),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${w['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                  Text(roleName(w['role']), style: TextStyle(fontSize: 14, color: kMuted)),
                  if (start.isNotEmpty) Text(tw('Сменасы $start-де басталады', 'Смена начинается в $start', 'Shift starts at $start', 'Smenasi $start da boshlanadi', 'Сменасы $start башталат'), style: TextStyle(fontSize: 13, color: kMuted)),
                  if (since.isNotEmpty) Text(tw('Белгілеуі ${dmy(since)} басталған', 'Отмечается с ${dmy(since)}', 'Marks since ${dmy(since)}', '${dmy(since)} dan beri belgilaydi', '${dmy(since)} бери белгилейт'), style: TextStyle(fontSize: 13, color: kMuted)),
                ]),
              ),
            ]),
            if (phone.isNotEmpty || !courier) ...[
              const SizedBox(height: 14),
              Row(children: [
                if (phone.isNotEmpty) Expanded(child: OutlinedButton.icon(onPressed: () => openUrl('tel:8$phone'), icon: const Ico(Far.phone, size: 16), label: FittedBox(child: Text(tw('Қоңырау', 'Позвонить', 'Call', 'Qo‘ng‘iroq', 'Чалуу'))))),
                if (phone.isNotEmpty && !courier) const SizedBox(width: 10),
                if (!courier) Expanded(child: FilledButton.icon(onPressed: () => giveTask(context, 'u:${w['id']}'), icon: const Ico(Far.plus, size: 16, color: Colors.white), label: FittedBox(child: Text(tw('Тапсырма беру', 'Дать задачу', 'Give a task', 'Vazifa berish', 'Тапшырма берүү'))))),
              ]),
            ],
          ]),
        ),
      ),
      if (pay is Map) ...[
        const SizedBox(height: 10),
        Panel(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PayScreen(u: _i(w['id']), name: '${w['name']}', month: '${d['m']}'))),
          child: Row(children: [
            Ico(Fal.wallet, size: 20, color: kGreenH),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tw('Осы айдағы жалақысы', 'Зарплата за месяц', 'Salary this month', 'Shu oydagi ish haqi', 'Ушул айдагы айлыгы'), style: TextStyle(fontSize: 13, color: kMuted)),
                Text(money(_i(pay['acc'])), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ]),
            ),
            if (pay['bal'] != null)
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(tw('Қалдық', 'Остаток', 'Balance', 'Qoldiq', 'Калдык'), style: TextStyle(fontSize: 13, color: kMuted)),
                Text(money(_i(pay['bal'])), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: _i(pay['bal']) < 0 ? kRed : kGreenInk)),
              ]),
            const SizedBox(width: 10),
            Ico(Far.chevronRight, size: 13, color: kMuted),
          ]),
        ),
      ],
      if (_i(w['tasks']) > 0) ...[
        const SizedBox(height: 10),
        Panel(
          child: Row(children: [
            Ico(Fal.tasks, size: 20, color: kGreenH),
            const SizedBox(width: 12),
            Expanded(child: Text(tw('Осы айда орындаған тапсырмасы', 'Выполнено задач за месяц', 'Tasks done this month', 'Shu oyda bajargan vazifalari', 'Ушул айда аткарган тапшырмасы'), style: const TextStyle(fontSize: 15))),
            Text('${_i(w['tasks'])}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ]),
        ),
      ],
      const SizedBox(height: 10),
    ];
  }
}
