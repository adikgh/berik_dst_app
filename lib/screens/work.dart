import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../native.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';

const _amber = Color(0xFF9A5B00);
const _red = Color(0xFFC93A3A);

/// «Жұмыс»: бетпен және орынмен «Келдім» / «Кеттім», бүгінгі уақыты, соңғы күндері
class WorkScreen extends StatefulWidget {
  final void Function(int left) onTasks;
  final VoidCallback openTasks;
  const WorkScreen({super.key, required this.onTasks, required this.openTasks});

  @override
  State<WorkScreen> createState() => _WorkScreenState();
}

class _WorkScreenState extends State<WorkScreen> with WidgetsBindingObserver {
  Map<String, dynamic>? _d;
  Object? _err;
  Timer? _timer;
  bool _always = true;
  bool _precise = true;

  /// Батырмада тұратын қадам аты; null болса бос
  String? _step;
  DateTime _at = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _step == null) _load();
  }

  List<Map<String, dynamic>> get _places => List<Map<String, dynamic>>.from(_d?['places'] as List? ?? []);
  Map<String, dynamic>? get _shift => _d?['shift'] as Map<String, dynamic>?;

  /// Курьер жұмыс бойы жолда жүреді: шыққаны жазылмайды, тек қайтып келгені кезекке тұрғызады (кезек қосулы болса)
  bool get _queue => _d?['queue'] == true;
  bool get _watch => _d?['track'] != false || _queue;

  Future<void> _load() async {
    try {
      final d = await Api.i.get('att');
      if (!mounted) return;
      setState(() {
        _d = d;
        _at = DateTime.now();
        _err = null;
      });
      Api.i.onShift.value = d['shift'] != null;
      widget.onTasks((d['tasks_left'] as num).toInt());
      await _config();
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  /// Аймақтарды iOS-қа беру: шыққан-кіргенін телефонның өзі бақылайды
  Future<void> _config() async {
    if (!Native.supported || Api.i.token == null) return;
    try {
      final p = await Native.config(
          places: _watch || _shift == null ? _places : const [], shift: _watch && _shift != null, quiet: _queue, server: Api.i.server, token: Api.i.token!, lang: Api.i.lang);
      if (mounted) {
        setState(() {
          _always = p['always'] == true;
          _precise = p['precise'] == true;
        });
      }
    } on PlatformException catch (_) {}
  }

  void _msg(String s, {bool settings = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(s),
        duration: const Duration(seconds: 6),
        action: settings ? SnackBarAction(label: tw('Баптау', 'Настройки'), onPressed: Native.openSettings) : null,
      ));
  }

  Future<bool> _ask(String title, String text, String ok, {String? no}) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(text)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no ?? tw('Болдырмау', 'Отмена'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
          ],
        ),
      ) ??
      false;

  /// Ортақ орама: қадамдарды көрсету, қатені адам тілінде шығару
  Future<void> _run(Future<void> Function() f) async {
    if (_step != null) return;
    try {
      await f();
    } catch (e) {
      final x = e is PlatformException ? ApiError(e.code) : e;
      if (mounted) _msg(errText(x), settings: '$x' == 'loc_denied' || '$x' == 'no_camera');
    } finally {
      if (mounted) setState(() => _step = null);
      await _load();
    }
  }

  void _setStep(String s) => setState(() => _step = s);

  Future<void> _enroll() => _run(() async {
        final ok = await _ask(
          tw('Бетті тіркеу', 'Регистрация лица'),
          tw('Бетіңіз тек жұмысқа келгеніңізді тексеруге қолданылады.\n\nСерверде бетіңіздің сандық үлгісі сақталады, одан суретті қайта жасау мүмкін емес. Кішкентай сурет Бастық растағанша ғана тұрады, сосын өшеді. Үлгіні кез келген уақытта Бастыққа айтып өшірте аласыз.\n\nЖарық жерде, көзілдіріксіз және баскиімсіз түсіңіз.',
              'Лицо используется только для отметки прихода на работу.\n\nНа сервере хранится цифровой шаблон лица, фото из него восстановить нельзя. Маленькое фото хранится только до подтверждения руководителем, затем удаляется. Шаблон можно удалить в любой момент через руководителя.\n\nСнимайтесь при хорошем свете, без очков и головного убора.'),
          tw('Келісемін', 'Согласен'),
        );
        if (!ok || !mounted) return;
        _setStep(tw('Бет түсіріліп жатыр', 'Снимаем лицо'));
        final f = await Native.face(enroll: true, lang: Api.i.lang);
        if (f == null || !mounted) return;
        _setStep(tw('Сақталып жатыр', 'Сохраняем'));
        final r = await Api.i.post('att_face', {'vec': f['vec'], 'photo': f['photo']});
        if (!mounted) return;
        _msg(r['face'] == 'ok'
            ? tw('Бетіңіз тіркелді', 'Лицо зарегистрировано')
            : tw('Тіркелді. Бастық растайды, оған дейін де белгілей бересіз', 'Готово. Руководитель подтвердит, отмечаться можно уже сейчас'));
      });

  Future<void> _mark(bool come) => _run(() async {
        if (!come && !await _ask(tw('Жұмысты аяқтайсыз ба?', 'Завершить работу?'), tw('Кеткен уақытыңыз жазылады.', 'Будет записано время ухода.'), tw('Кеттім', 'Ушёл'))) return;
        if (!mounted) return;
        _setStep(tw('Орныңыз тексеріліп жатыр', 'Проверяем место'));
        final loc = await Native.locate();
        // Камераны ашпай тұрып орнын тексереміз: сервер алдымен орынды қарайды, үлгі жоқ болса face_bad қайтарады
        if (come) {
          try {
            await Api.i.post('att_in', loc);
          } on ApiError catch (e) {
            if (e.code != 'face_bad') rethrow;
          }
        }
        if (!mounted) return;
        _setStep(tw('Бетіңіз тексеріліп жатыр', 'Проверяем лицо'));
        final f = await Native.face(enroll: false, lang: Api.i.lang);
        if (f == null || !mounted) return;
        _setStep(tw('Жазылып жатыр', 'Записываем'));
        final r = await Api.i.post(come ? 'att_in' : 'att_out', {...loc, 'vec': f['vec']});
        if (!mounted) return;
        final t = hm((r['at'] as num).toInt());
        _msg(come ? tw('Келгеніңіз жазылды: $t', 'Приход записан: $t') : tw('Кеткеніңіз жазылды: $t', 'Уход записан: $t'));
        if (come && !_always && _watch) await _permit();
      });

  Future<void> _permit() async {
    final ok = await _ask(
      tw('Локацияны «Әрдайым» қылыңыз', 'Разрешите геолокацию «Всегда»'),
      _queue
          ? tw(
              'Жеткізіп болып жұмыс орнына қайтқанда кезекке өзіңіз тұрасыз, программаны ашудың керегі жоқ. Қай жерде жүргеніңіз жазылмайды.\n\nШыққан терезеде «Всегда» не «Always» таңдаңыз, «Точная геопозиция» қосулы болсын.',
              'После доставки вы сами встанете в очередь, когда вернётесь, программу открывать не нужно. Где вы ездите, не записывается.\n\nВ окне выберите «Всегда», «Точная геопозиция» должна быть включена.')
          : tw(
              'Смена кезінде жұмыс аймағынан шыққан және қайта кірген уақытыңыз осыған қарап жазылады. Қай жерде жүргеніңіз жазылмайды, сменадан тыс уақытта бақылау болмайды.\n\nШыққан терезеде «Всегда» не «Always» таңдаңыз, «Точная геопозиция» қосулы болсын.',
              'По ней записывается время выхода из рабочей зоны и возвращения во время смены. Ваше местоположение не записывается, вне смены контроля нет.\n\nВ окне выберите «Всегда», «Точная геопозиция» должна быть включена.'),
      tw('Рұқсат беру', 'Разрешить'),
      no: tw('Кейін', 'Позже'),
    );
    if (!ok) return;
    await Native.askAlways();
    await _config();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tw('Жұмыс', 'Работа'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: _d == null
          ? Center(
              child: _err == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(padding: const EdgeInsets.all(16), child: Text(errText(_err!), textAlign: TextAlign.center)),
                      FilledButton(onPressed: _load, child: Text(tw('Қайталау', 'Повторить'))),
                    ]))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: listPad(context), children: [
                _main(),
                if ((_d!['tasks_left'] as num) > 0) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.checklist, color: kGreen),
                      title: Text(tw('Бүгін ${_d!['tasks_left']} тапсырма қалды', 'Сегодня осталось задач: ${_d!['tasks_left']}'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: widget.openTasks,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(tw('Соңғы 30 күн', 'Последние 30 дней'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                _history(),
              ]),
            ),
    );
  }

  Widget _main() {
    final s = _shift;
    final face = '${_d!['face']}';
    final start = '${_d!['start']}';
    final names = _places.map((p) => '${p['name']}').join(', ');
    final children = <Widget>[
      Text('${_d!['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      if ('${_d!['role']}'.isNotEmpty || start.isNotEmpty)
        Text(['${_d!['role']}', if (start.isNotEmpty) tw('смена $start-де басталады', 'смена с $start')].where((x) => x.isNotEmpty).join(' · '),
            style: const TextStyle(color: Colors.black54)),
      const SizedBox(height: 16),
    ];
    if (s != null) {
      final now = (_d!['now'] as num).toInt() + DateTime.now().difference(_at).inSeconds;
      final min = ((now - (s['in'] as num)) / 60).floor();
      children.addAll([
        Text(dur(min < 0 ? 0 : min), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: kGreen, height: 1.1)),
        const SizedBox(height: 4),
        Text(tw('${hm((s['in'] as num).toInt())}-де келдіңіз', 'Пришли в ${hm((s['in'] as num).toInt())}'), style: const TextStyle(fontSize: 15)),
        if (s['away_now'] == true)
          _note(tw('Қазір жұмыс аймағынан тыссыз', 'Сейчас вы вне рабочей зоны'), _amber)
        else if ((s['away'] as num) > 0)
          Text(tw('Сыртта болдыңыз: ${dur((s['away'] as num).toInt())}', 'Были вне зоны: ${dur((s['away'] as num).toInt())}'), style: const TextStyle(color: Colors.black54)),
      ]);
    } else {
      children.add(Text(
        names.isEmpty
            ? tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место')
            : tw('«Келдім» батырмасы тек жұмыс орнында өтеді: $names', 'Отметка прихода работает только на месте: $names'),
        style: const TextStyle(fontSize: 15),
      ));
    }
    children.add(const SizedBox(height: 16));
    if (!Native.supported) {
      children.add(_note(tw('Бетпен белгілеу әзірге тек iPhone-да бар', 'Отметка по лицу пока только на iPhone'), _amber));
    } else if (face == 'none') {
      children.add(_button(tw('Бетімді тіркеу', 'Зарегистрировать лицо'), Icons.face, _enroll));
      children.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(tw('Бір рет тіркейсіз, сосын «Келдім» ашылады', 'Один раз, затем откроется отметка прихода'), style: const TextStyle(color: Colors.black54)),
      ));
    } else {
      children.add(s == null
          ? _button(tw('Келдім', 'Пришёл'), Icons.login, names.isEmpty ? null : () => _mark(true))
          : _button(tw('Кеттім', 'Ушёл'), Icons.logout, () => _mark(false), color: const Color(0xFF1C1F1D)));
      if (face == 'wait') {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Expanded(child: Text(tw('Бетіңізді Бастық әлі растаған жоқ', 'Лицо ещё не подтверждено руководителем'), style: const TextStyle(color: _amber))),
            TextButton(onPressed: _step == null ? _enroll : null, child: Text(tw('Қайта түсу', 'Переснять'))),
          ]),
        ));
      }
      if (s != null && _watch && (!_always || !_precise)) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Expanded(
                child: Text(
                    _queue
                        ? tw('Локация толық қосылмаған, қайтқанда кезекке өзіңіз батырмамен тұрасыз', 'Геолокация включена не полностью, в очередь вставайте кнопкой')
                        : tw('Локация толық қосылмаған, Бастыққа «локациясы өшік» деп көрінеді', 'Геолокация включена не полностью, руководитель это видит'),
                    style: const TextStyle(color: _red))),
            TextButton(onPressed: _permit, child: Text(tw('Қосу', 'Включить'))),
          ]),
        ));
      }
    }
    return Card(
      child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );
  }

  Widget _note(String s, Color c) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(s, style: TextStyle(color: c, fontWeight: FontWeight.w600)),
      );

  Widget _button(String text, IconData icon, VoidCallback? f, {Color color = kGreen}) => FilledButton(
        style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size.fromHeight(60)),
        onPressed: _step != null ? null : f,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _step != null ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : Icon(icon),
          const SizedBox(width: 10),
          Flexible(child: Text(_step ?? text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _history() {
    final days = List<Map<String, dynamic>>.from(_d!['days'] as List);
    if (days.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(tw('Әзірге белгіленген күн жоқ', 'Отмеченных дней пока нет'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black45)),
      );
    }
    final wd = Api.i.lang == 'ru' ? ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'] : ['Дс', 'Сс', 'Ср', 'Бс', 'Жм', 'Сб', 'Жс'];
    return Card(
      child: Column(children: [
        for (var i = 0; i < days.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFEDEFEC)),
          Builder(builder: (_) {
            final r = days[i];
            final d = DateTime.parse('${r['day']}');
            final out = (r['out'] as num).toInt();
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(children: [
                SizedBox(
                  width: 72,
                  child:
                      Text('${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} ${wd[d.weekday - 1]}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${hm((r['in'] as num).toInt())} – ${out > 0 ? hm(out) : (r['miss'] == true ? '?' : tw('жұмыста', 'на работе'))}'),
                    if (r['miss'] == true)
                      Text(tw('кетуі белгіленбеген', 'уход не отмечен'), style: const TextStyle(color: _red, fontSize: 13))
                    else if ((r['away'] as num) > 0)
                      Text(tw('сыртта ${dur((r['away'] as num).toInt())}', 'вне зоны ${dur((r['away'] as num).toInt())}'),
                          style: const TextStyle(color: Colors.black54, fontSize: 13)),
                  ]),
                ),
                if (r['miss'] != true) Text(dur((r['min'] as num).toInt()), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            );
          }),
        ],
      ]),
    );
  }
}
