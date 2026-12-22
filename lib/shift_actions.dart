import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'native.dart';
import 'shift.dart';
import 't.dart';
import 'widgets/ui.dart';

/// Бетпен және орынмен белгілеу қадамдары: бастау беті мен «Жұмыс» екеуі де осыны қолданады
mixin ShiftActions<T extends StatefulWidget> on State<T> {
  /// Батырмада тұратын қадам аты; null болса бос
  String? step;

  void msg(String s, {bool settings = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(s),
        duration: const Duration(seconds: 6),
        action: settings ? SnackBarAction(label: tw('Баптау', 'Настройки'), onPressed: Native.openSettings) : null,
      ));
  }

  Future<bool> _ask(String title, String text, String ok, {String? no}) => askSheet(context, title: title, text: text, ok: ok, no: no);

  /// Ортақ орама: қадамдарды көрсету, қатені адам тілінде шығару
  Future<void> run(Future<void> Function() f) async {
    if (step != null) return;
    try {
      await f();
    } catch (e) {
      final x = e is PlatformException ? ApiError(e.code) : e;
      if (mounted) msg(errText(x), settings: '$x' == 'loc_denied' || '$x' == 'no_camera');
    } finally {
      if (mounted) setState(() => step = null);
      await Shift.i.load();
    }
  }

  void setStep(String s) => setState(() => step = s);

  Future<void> enroll() => run(() async {
        final ok = await _ask(
          tw('Бетті тіркеу', 'Регистрация лица'),
          tw('Бетіңіз тек жұмысқа келгеніңізді тексеруге қолданылады.\n\nСерверде бетіңіздің сандық үлгісі сақталады, одан суретті қайта жасау мүмкін емес. Кішкентай сурет Бастық растағанша ғана тұрады, сосын өшеді. Үлгіні кез келген уақытта Бастыққа айтып өшірте аласыз.\n\nЖарық жерде, көзілдіріксіз және баскиімсіз түсіңіз.',
              'Лицо используется только для отметки прихода на работу.\n\nНа сервере хранится цифровой шаблон лица, фото из него восстановить нельзя. Маленькое фото хранится только до подтверждения руководителем, затем удаляется. Шаблон можно удалить в любой момент через руководителя.\n\nСнимайтесь при хорошем свете, без очков и головного убора.'),
          tw('Келісемін', 'Согласен'),
        );
        if (!ok || !mounted) return;
        setStep(tw('Бет түсіріліп жатыр', 'Снимаем лицо'));
        final f = await Native.face(enroll: true, lang: Api.i.lang);
        if (f == null || !mounted) return;
        setStep(tw('Сақталып жатыр', 'Сохраняем'));
        final r = await Api.i.post('att_face', {'vec': f['vec'], 'photo': f['photo']});
        if (!mounted) return;
        msg(r['face'] == 'ok'
            ? tw('Бетіңіз тіркелді', 'Лицо зарегистрировано')
            : tw('Тіркелді. Бастық растайды, оған дейін де белгілей бересіз', 'Готово. Руководитель подтвердит, отмечаться можно уже сейчас'));
      });

  Future<void> mark(bool come) => run(() async {
        setStep(tw('Орныңыз тексеріліп жатыр', 'Проверяем место'));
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
        setStep(tw('Бетіңіз тексеріліп жатыр', 'Проверяем лицо'));
        final f = await Native.face(enroll: false, lang: Api.i.lang);
        if (f == null || !mounted) return;
        setStep(tw('Жазылып жатыр', 'Записываем'));
        final r = await Api.i.post(come ? 'att_in' : 'att_out', {...loc, 'vec': f['vec']});
        if (!come) Shift.i.skipAt = DateTime.now(); // кеткен адамға бастау беті бірден қайта шықпасын
        if (!mounted) return;
        final t = hm((r['at'] as num).toInt());
        msg(come ? tw('Келгеніңіз жазылды: $t', 'Приход записан: $t') : tw('Кеткеніңіз жазылды: $t', 'Уход записан: $t'));
        if (come && !Shift.i.always && Shift.i.watch) await permit();
      });

  Future<void> permit() async {
    final ok = await _ask(
      tw('Локацияны «Әрдайым» қылыңыз', 'Разрешите геолокацию «Всегда»'),
      Shift.i.queue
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
    await Shift.i.config();
  }
}
