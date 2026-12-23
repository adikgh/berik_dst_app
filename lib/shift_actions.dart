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

  /// [done]: іс бітті, бет ауысқалы тұр; [good]: қате емес, жақсы хабар
  void msg(String s, {bool settings = false, bool done = false, bool good = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(s),
        duration: const Duration(seconds: 6),
        action: settings ? SnackBarAction(label: tw('Баптау', 'Настройки', 'Settings', 'Sozlamalar', 'Жөндөөлөр'), onPressed: Native.openSettings) : null,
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
      if (mounted) msg(errText(x), settings: '$x' == 'loc_denied' || '$x' == 'loc_off' || '$x' == 'no_camera');
    } finally {
      if (mounted) setState(() => step = null);
      await Shift.i.load();
    }
  }

  void setStep(String s) => setState(() => step = s);

  Future<void> enroll() => run(() async {
        final ok = await _ask(
          tw('Бетті тіркеу', 'Регистрация лица', 'Face registration', 'Yuzni ro‘yxatga olish', 'Бетти каттоо'),
          tw('Бетіңіз тек жұмысқа келгеніңізді тексеруге қолданылады.\n\nСерверде бетіңіздің сандық үлгісі сақталады, одан суретті қайта жасау мүмкін емес. Кішкентай сурет Бастық растағанша ғана тұрады, сосын өшеді. Үлгіні кез келген уақытта Бастыққа айтып өшірте аласыз.\n\nЖарық жерде, көзілдіріксіз және баскиімсіз түсіңіз.',
              'Лицо используется только для отметки прихода на работу.\n\nНа сервере хранится цифровой шаблон лица, фото из него восстановить нельзя. Маленькое фото хранится только до подтверждения руководителем, затем удаляется. Шаблон можно удалить в любой момент через руководителя.\n\nСнимайтесь при хорошем свете, без очков и головного убора.', 'Your face is used only to check that you came to work.\n\nThe server keeps a numeric template of your face, and a photo cannot be restored from it. A small photo is kept only until the boss confirms it, then it is deleted. You can ask the boss to delete the template at any time.\n\nTake it in good light, without glasses or a hat.', 'Yuzingiz faqat ishga kelganingizni tekshirish uchun ishlatiladi.\n\nServerda yuzingizning raqamli namunasi saqlanadi, undan suratni qayta tiklab bo‘lmaydi. Kichik surat rahbar tasdiqlaguncha turadi, keyin o‘chadi. Namunani istagan vaqtda rahbarga aytib o‘chirtirishingiz mumkin.\n\nYorug‘ joyda, ko‘zoynaksiz va bosh kiyimsiz tushing.', 'Бетиңиз жумушка келгениңизди текшерүү үчүн гана колдонулат.\n\nСерверде бетиңиздин сандык үлгүсү сакталат, андан сүрөттү кайра жасоо мүмкүн эмес. Кичинекей сүрөт жетекчи ырастаганга чейин гана турат, анан өчөт. Үлгүнү каалаган убакта жетекчиге айтып өчүртө аласыз.\n\nЖарык жерде, көз айнексиз жана баш кийимсиз түшүңүз.'),
          tw('Келісемін', 'Согласен', 'I agree', 'Roziman', 'Макулмун'),
        );
        if (!ok || !mounted) return;
        setStep(tw('Бет түсіріліп жатыр', 'Снимаем лицо', 'Capturing your face', 'Yuz olinmoqda', 'Бет тартылып жатат'));
        final f = await Native.face(enroll: true, lang: Api.i.lang);
        if (f == null || !mounted) return;
        setStep(tw('Сақталып жатыр', 'Сохраняем', 'Saving', 'Saqlanmoqda', 'Сакталып жатат'));
        final r = await Api.i.post('att_face', {'vec': f['vec'], 'photo': f['photo']});
        if (!mounted) return;
        msg(r['face'] == 'ok'
            ? tw('Бетіңіз тіркелді', 'Лицо зарегистрировано', 'Your face is registered', 'Yuzingiz ro‘yxatga olindi', 'Бетиңиз катталды')
            : tw('Тіркелді. Бастық растайды, оған дейін де белгілей бересіз', 'Готово. Руководитель подтвердит, отмечаться можно уже сейчас', 'Registered. The boss will confirm it, you can check in already', 'Ro‘yxatga olindi. Rahbar tasdiqlaydi, ungacha ham belgilayverasiz', 'Катталды. Жетекчи ырастайт, ага чейин да белгилей бересиз'), good: true);
      });

  Future<void> mark(bool come) => run(() async {
        setStep(tw('Орныңыз тексеріліп жатыр', 'Проверяем место', 'Checking your location', 'Joyingiz tekshirilmoqda', 'Ордуңуз текшерилип жатат'));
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
        setStep(tw('Бетіңіз тексеріліп жатыр', 'Проверяем лицо', 'Checking your face', 'Yuzingiz tekshirilmoqda', 'Бетиңиз текшерилип жатат'));
        final f = await Native.face(enroll: false, lang: Api.i.lang);
        if (f == null || !mounted) return;
        setStep(tw('Жазылып жатыр', 'Записываем', 'Recording', 'Yozilmoqda', 'Жазылып жатат'));
        final r = await Api.i.post(come ? 'att_in' : 'att_out', {...loc, 'vec': f['vec']});
        if (!come) Shift.i.skipAt = DateTime.now(); // кеткен адамға бастау беті бірден қайта шықпасын
        if (!mounted) return;
        final t = hm((r['at'] as num).toInt());
        msg(come ? tw('Келгеніңіз жазылды: $t', 'Приход записан: $t', 'Arrival recorded: $t', 'Kelganingiz yozildi: $t', 'Келгениңиз жазылды: $t') : tw('Кеткеніңіз жазылды: $t', 'Уход записан: $t', 'Leaving recorded: $t', 'Ketganingiz yozildi: $t', 'Кеткениңиз жазылды: $t'), done: true);
        if (come && !Shift.i.always && Shift.i.watch) await permit();
      });

  Future<void> permit() async {
    if (Native.android) return _permitAndroid();
    final ok = await _ask(
      tw('Локацияны «Әрдайым» қылыңыз', 'Разрешите геолокацию «Всегда»', 'Allow location “Always”', 'Joylashuvga «Doim» ruxsat bering', 'Локацияны «Ар дайым» кылыңыз'),
      Shift.i.queue
          ? tw(
              'Жеткізіп болып жұмыс орнына қайтқанда кезекке өзіңіз тұрасыз, программаны ашудың керегі жоқ. Қай жерде жүргеніңіз жазылмайды.\n\nШыққан терезеде «Всегда» не «Always» таңдаңыз, «Точная геопозиция» қосулы болсын.',
              'После доставки вы сами встанете в очередь, когда вернётесь, программу открывать не нужно. Где вы ездите, не записывается.\n\nВ окне выберите «Всегда», «Точная геопозиция» должна быть включена.', 'After a delivery you join the queue by yourself when you are back at work, no need to open the app. Where you go is not recorded.\n\nIn the window choose “Always” and keep “Precise Location” on.', 'Yetkazib bo‘lib ish joyiga qaytganda navbatga o‘zingiz turasiz, ilovani ochish shart emas. Qayerda yurganingiz yozilmaydi.\n\nChiqqan oynada «Always» yoki «Всегда»ni tanlang, «Точная геопозиция» yoqilgan bo‘lsin.', 'Жеткирип бүтүп жумуш ордуна кайтканда кезекке өзүңүз турасыз, программаны ачуунун кереги жок. Кайда жүргөнүңүз жазылбайт.\n\nЧыккан терезеде «Всегда» же «Always» тандаңыз, «Точная геопозиция» күйүп турсун.')
          : tw(
              'Смена кезінде жұмыс аймағынан шыққан және қайта кірген уақытыңыз осыған қарап жазылады. Қай жерде жүргеніңіз жазылмайды, сменадан тыс уақытта бақылау болмайды.\n\nШыққан терезеде «Всегда» не «Always» таңдаңыз, «Точная геопозиция» қосулы болсын.',
              'По ней записывается время выхода из рабочей зоны и возвращения во время смены. Ваше местоположение не записывается, вне смены контроля нет.\n\nВ окне выберите «Всегда», «Точная геопозиция» должна быть включена.', 'It is used to record when you leave the work area and come back during the shift. Where you go is not recorded, and there is no tracking outside the shift.\n\nIn the window choose “Always” and keep “Precise Location” on.', 'Smena vaqtida ish hududidan chiqqan va qaytgan vaqtingiz shunga qarab yoziladi. Qayerda yurganingiz yozilmaydi, smenadan tashqari nazorat yo‘q.\n\nChiqqan oynada «Always» yoki «Всегда»ni tanlang, «Точная геопозиция» yoqilgan bo‘lsin.', 'Смена учурунда жумуш аймагынан чыккан жана кайткан убактыңыз ушуга карап жазылат. Кайда жүргөнүңүз жазылбайт, сменадан тышкары көзөмөл жок.\n\nЧыккан терезеде «Всегда» же «Always» тандаңыз, «Точная геопозиция» күйүп турсун.'),
      tw('Рұқсат беру', 'Разрешить', 'Allow', 'Ruxsat berish', 'Уруксат берүү'),
      no: tw('Кейін', 'Позже', 'Later', 'Keyinroq', 'Кийин'),
    );
    if (!ok) return;
    await Native.askAlways();
    await Shift.i.config();
  }

  /// Android-та «Әрдайым» керек емес: смена кезінде бақылау хабарламасы тұрады. Бірақ телефон батареяны үнемдеп, оны жауып тастауы мүмкін
  Future<void> _permitAndroid() async {
    final ok = !Shift.i.precise ||
        await _ask(
          tw('Фонда жұмыс істеуге рұқсат беріңіз', 'Разрешите работу в фоне', 'Allow work in the background', 'Fonda ishlashga ruxsat bering', 'Фондо иштөөгө уруксат бериңиз'),
          Shift.i.queue
              ? tw(
                  'Жеткізіп болып жұмыс орнына қайтқанда кезекке өзіңіз тұрасыз. Қай жерде жүргеніңіз жазылмайды.\n\nРұқсат болмаса, телефон батареяны үнемдеп, программаны жауып тастауы мүмкін.',
                  'После доставки вы сами встанете в очередь, когда вернётесь. Где вы ездите, не записывается.\n\nБез разрешения телефон может закрыть приложение ради экономии батареи.',
                  'After a delivery you join the queue by yourself when you are back at work. Where you go is not recorded.\n\nWithout this the phone may close the app to save battery.',
                  'Yetkazib bo‘lib ish joyiga qaytganda navbatga o‘zingiz turasiz. Qayerda yurganingiz yozilmaydi.\n\nRuxsat bo‘lmasa, telefon batareyani tejab, ilovani yopib qo‘yishi mumkin.',
                  'Жеткирип бүтүп жумуш ордуна кайтканда кезекке өзүңүз турасыз. Кайда жүргөнүңүз жазылбайт.\n\nУруксат болбосо, телефон батареяны үнөмдөп, программаны жаап салышы мүмкүн.')
              : tw(
                  'Смена кезінде жұмыс орнынан шыққан және қайтқан уақытыңыз жазылады. Қай жерде жүргеніңіз жазылмайды, сменадан тыс уақытта бақылау болмайды.\n\nРұқсат болмаса, телефон батареяны үнемдеп, программаны жауып тастауы мүмкін.',
                  'Во время смены записывается время выхода с работы и возвращения. Ваше местоположение не записывается, вне смены контроля нет.\n\nБез разрешения телефон может закрыть приложение ради экономии батареи.',
                  'During the shift the app records when you leave work and come back. Where you go is not recorded, and there is no tracking outside the shift.\n\nWithout this the phone may close the app to save battery.',
                  'Smena vaqtida ish joyidan chiqqan va qaytgan vaqtingiz yoziladi. Qayerda yurganingiz yozilmaydi, smenadan tashqari nazorat yo‘q.\n\nRuxsat bo‘lmasa, telefon batareyani tejab, ilovani yopib qo‘yishi mumkin.',
                  'Смена учурунда жумуш ордунан чыккан жана кайткан убактыңыз жазылат. Кайда жүргөнүңүз жазылбайт, сменадан тышкары көзөмөл жок.\n\nУруксат болбосо, телефон батареяны үнөмдөп, программаны жаап салышы мүмкүн.'),
          tw('Рұқсат беру', 'Разрешить', 'Allow', 'Ruxsat berish', 'Уруксат берүү'),
          no: tw('Кейін', 'Позже', 'Later', 'Keyinroq', 'Кийин'),
        );
    if (!ok) return;
    await Native.askAlways();
    await Shift.i.config();
  }
}
