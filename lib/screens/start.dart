import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../native.dart';
import '../shift.dart';
import '../shift_actions.dart';
import '../t.dart';
import '../widgets/ui.dart';

const _wdKz = ['Дүйсенбі', 'Сейсенбі', 'Сәрсенбі', 'Бейсенбі', 'Жұма', 'Сенбі', 'Жексенбі'];
const _wdRu = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const _mKz = ['қаңтар', 'ақпан', 'наурыз', 'сәуір', 'мамыр', 'маусым', 'шілде', 'тамыз', 'қыркүйек', 'қазан', 'қараша', 'желтоқсан'];
const _mRu = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];

/// Кірген соң бірінші шығатын бет: тек жұмысты бастау. Мәзір жоқ, басталған не өткізілген соң қалған беттер ашылады
class StartScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  const StartScreen({super.key, required this.me});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> with ShiftActions {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Shift.i.d!;
    final u = widget.me['user'] as Map<String, dynamic>;
    final n = DateTime.now();
    final ru = Api.i.lang == 'ru';
    final start = '${d['start']}';
    final face = '${d['face']}';
    final pl = {for (final p in Shift.i.places) '${p['name']}'}.toList();
    final names = pl.take(2).join(', ') + (pl.length > 2 ? tw(', тағы ${pl.length - 2}', ', ещё ${pl.length - 2}') : '');
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Row(children: [
                    Avatar('${d['name']}', img: '${u['img'] ?? ''}', size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${d['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        Text(['${d['role']}', '${(widget.me['company'] as Map)['name']}'].where((x) => x.isNotEmpty).join(' · '),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF6B726D))),
                      ]),
                    ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(children: [
                      Text('${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 84, fontWeight: FontWeight.w800, height: 1, letterSpacing: -2, color: kInk, fontFeatures: [FontFeature.tabularFigures()])),
                      const SizedBox(height: 10),
                      Text('${(ru ? _wdRu : _wdKz)[n.weekday - 1]}, ${n.day} ${(ru ? _mRu : _mKz)[n.month - 1]}', style: const TextStyle(fontSize: 17, color: Color(0xFF6B726D))),
                      const SizedBox(height: 28),
                      if (names.isNotEmpty) _line(Icons.place_outlined, names),
                      if (start.isNotEmpty) _line(Icons.schedule, tw('Смена $start-де басталады', 'Смена с $start')),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!Native.supported)
                      _hint(tw('Бетпен белгілеу әзірге тек iPhone-да бар', 'Отметка по лицу пока только на iPhone'))
                    else if (names.isEmpty)
                      _hint(tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место'))
                    else if (face == 'none')
                      _hint(tw('Алдымен бетіңізді бір рет тіркеңіз', 'Сначала один раз зарегистрируйте лицо')),
                    if (Native.supported && face == 'none')
                      FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 64), shape: const StadiumBorder()),
                        onPressed: step == null ? enroll : null,
                        icon: step == null ? const Icon(Icons.face) : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
                        label: Text(step ?? tw('Бетімді тіркеу', 'Зарегистрировать лицо'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      )
                    else
                      SwipeButton(text: tw('Жұмысты бастау', 'Начать работу'), icon: Icons.login, step: step, onDone: Native.supported && names.isNotEmpty ? () => mark(true) : null),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFF6B726D), minimumSize: const Size(120, 44)),
                        onPressed: step == null ? Shift.i.skip : null,
                        child: Text(tw('Өткізіп жіберу', 'Пропустить'), style: const TextStyle(fontSize: 14)),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(IconData i, String s) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(i, size: 18, color: const Color(0xFF6B726D)),
          const SizedBox(width: 6),
          Flexible(child: Text(s, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15))),
        ]),
      );

  Widget _hint(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(s, textAlign: TextAlign.center, style: const TextStyle(color: kAmber, fontWeight: FontWeight.w600)),
      );
}
