import 'package:flutter/services.dart';
import 'api.dart';

/// Программа мәтіндері: қазақша (стандарт) және орысша, сайттағы t::w('kz', 'ru') сияқты.
/// Тапсырыс статустары мен төлем атаулары серверден таңдалған тілде келеді.
String tw(String kz, String ru) => Api.i.lang == 'ru' ? ru : kz;

String money(num v) {
  final s = v.round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return '${v < 0 ? '-' : ''}$b ₸';
}

String meters(Object? m) {
  final v = m is num ? m : 0;
  return v < 1000 ? '${v.round()} ${tw('м', 'м')}' : '${(v / 1000).toStringAsFixed(1)} км';
}

/// Минут: «8 сағ 05 мин»
String dur(int min) {
  if (min < 60) return '$min мин';
  final m = min % 60;
  return '${min ~/ 60} ${tw('сағ', 'ч')}${m == 0 ? '' : ' ${m.toString().padLeft(2, '0')} мин'}';
}

String hm(int unix) {
  if (unix == 0) return '--:--';
  final d = DateTime.fromMillisecondsSinceEpoch(unix * 1000);
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 2026-12-22 → 22.12.2026
String dmy(String s) => s.split('-').reversed.join('.');

String qtyFmt(Object? q) {
  final n = (q as num?) ?? 0;
  return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
}

final digits = FilteringTextInputFormatter.digitsOnly;

String phoneFmt(String p) {
  final d = p.replaceAll(RegExp(r'\D'), '');
  if (d.length != 10) return p;
  return '8 (${d.substring(0, 3)}) ${d.substring(3, 6)}-${d.substring(6, 8)}-${d.substring(8)}';
}

/// Телефон маскасы 8 (700) 000-00-00, Berik сайттарындағыдай. Серверге соңғы 10 сан барады.
/// Жақша мен сызықша келесі сан жазылғанда ғана шығады, сондықтан өшіру батырмасы оларда тұрып қалмайды.
class PhoneMask extends TextInputFormatter {
  static final _no = RegExp(r'\D');
  static String _num(String s) => s.replaceAll(_no, '');

  static String _fmt(String d) {
    if (d.isEmpty) return '';
    final n = d.length;
    var o = '8 (${d.substring(0, n < 3 ? n : 3)}';
    if (n > 3) o += ') ${d.substring(3, n < 6 ? n : 6)}';
    if (n > 6) o += '-${d.substring(6, n < 8 ? n : 8)}';
    if (n > 8) o += '-${d.substring(8)}';
    return o;
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final s = newValue.text;
    final was = _num(oldValue.text);
    var d = _num(s);
    // Курсордың алдында неше сан тұр
    final end = newValue.selection.isValid ? newValue.selection.extentOffset : s.length;
    var at = _num(s.substring(0, end)).length;
    final erase = s.length < oldValue.text.length;

    // Тек жақша не сызықша өшсе, оның алдындағы сан өшеді
    if (erase && d == was && at > 0) {
      d = d.substring(0, at - 1) + d.substring(at);
      at--;
    }
    // Алдындағы 8 нөмірге кірмейді
    final eight = d.startsWith('8');
    if (eight) {
      d = d.substring(1);
      if (at > 0) at--;
    }
    if (d.length > 10) {
      // +7 707 … деп жазылған: 770 не 774 деген код жоқ, демек бірінші 7 елдің коды. Тұтас қойылған нөмірде де солай
      final typed = d.length == 11 && s.length == oldValue.text.length + 1;
      if (d.startsWith('7') && (!typed || d.startsWith('770') || d.startsWith('774'))) {
        d = d.substring(1);
        if (at > 0) at--;
      } else if (typed) {
        return oldValue;
      }
      if (d.length > 10) d = d.substring(0, 10);
    }
    if (d.isEmpty) {
      // Нөмірді 8-ден бастап жазған адамға 8 көрініп тұрады
      final t = eight && !erase ? '8 (' : '';
      return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    }
    final o = _fmt(d);
    if (at >= d.length) return TextEditingValue(text: o, selection: TextSelection.collapsed(offset: o.length));
    var i = 3;
    for (var n = 0; n < at; i++) {
      if (!_no.hasMatch(o[i])) n++;
    }
    return TextEditingValue(text: o, selection: TextSelection.collapsed(offset: i));
  }
}

/// Маскадағы нөмірдің 10 саны (толық жазылмаса, қысқа қайтады)
String phone10(String s) {
  final d = s.replaceAll(RegExp(r'\D'), '');
  return d.startsWith('8') || d.length > 10 ? d.substring(1) : d;
}

String errText(Object e) {
  final c = e.toString();
  switch (c) {
    case 'far':
      final d = e is ApiError ? e.data : const <String, dynamic>{};
      return tw('Сіз жұмыс орнында емессіз: «${d['place']}» орнына дейін ${meters(d['dist'])}',
          'Вы не на рабочем месте: до «${d['place']}» ${meters(d['dist'])}');
    case 'no_place':
      return tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место');
    case 'no_gps':
      return tw('Орныңыз анықталмады. Ашық жерге шығып, қайта көріңіз', 'Не удалось определить место. Выйдите на открытое место и повторите');
    case 'gps_weak':
      return tw('Локация дәл емес. Терезеге жақындап, қайта көріңіз', 'Неточная геолокация. Подойдите к окну и повторите');
    case 'loc_denied':
      return tw('Локацияға рұқсат жоқ. Телефон баптауынан қосыңыз', 'Нет доступа к геолокации. Включите в настройках телефона');
    case 'mock':
      return tw('Жалған локация анықталды', 'Обнаружена поддельная геолокация');
    case 'no_face':
      return tw('Алдымен бетіңізді тіркеңіз', 'Сначала зарегистрируйте лицо');
    case 'face_retry':
      return tw('Бет анық шықпады. Жарық жерде қайта көріңіз', 'Лицо видно нечётко. Повторите при хорошем свете');
    case 'face_other':
      return tw('Бет сәйкес келмеді', 'Лицо не совпало');
    case 'face_wait':
      return tw('Әрекет тым көп болды. 10 минуттан кейін көріңіз', 'Слишком много попыток. Повторите через 10 минут');
    case 'face_set':
      return tw('Бетіңіз расталған. Ауыстыру үшін Бастыққа айтыңыз', 'Лицо уже подтверждено. Для замены обратитесь к руководителю');
    case 'face_busy':
      return tw('Бұл бет басқа жұмысшыға тіркелген', 'Это лицо зарегистрировано на другого сотрудника');
    case 'face_bad':
      return tw('Бет оқылмады, қайта көріңіз', 'Лицо не распознано, повторите');
    case 'no_camera':
      return tw('Камераға рұқсат жоқ. Телефон баптауынан қосыңыз', 'Нет доступа к камере. Включите в настройках телефона');
    case 'timeout':
      return tw('Уақыт бітті, қайта көріңіз', 'Время вышло, повторите');
    case 'already':
      return tw('Келгеніңіз белгіленген', 'Приход уже отмечен');
    case 'no_shift':
      return tw('Ашық смена жоқ', 'Нет открытой смены');
    case 'task_other':
      return tw('Бұл тапсырманы басқа адам орындады', 'Задачу уже выполнил другой сотрудник');
    case 'text': // серверден дайын мәтін келді
      return e is ApiError ? '${e.data['text']}' : c;
    case 'has_orders':
      return tw('Қолыңызда әлі тапсырыс бар', 'У вас ещё есть заказы');
    case 'on_shift':
      return tw('Смена ашық. Алдымен «Кеттім» басыңыз', 'Смена открыта. Сначала отметьте «Ушёл»');
    case 'why':
      return tw('Себебін таңдаңыз', 'Укажите причину');
    case 'not_found':
      return tw('Табылмады, бетті жаңартыңыз', 'Не найдено, обновите страницу');
    case 'wrong':
      return tw('Нөмір не құпиясөз қате', 'Неверный номер или пароль');
    case 'no_access':
      return tw('Рұқсат жоқ. Бастыққа айтыңыз', 'Нет доступа. Обратитесь к руководителю');
    case 'network':
      return tw('Интернет не сервер жоқ', 'Нет интернета или сервера');
    case 'locked':
      return tw('Бұл тапсырысты енді өзгертуге болмайды', 'Этот заказ уже нельзя изменить');
    case 'phone':
      return tw('Нөмір 10 саннан тұруы керек', 'Номер должен быть из 10 цифр');
    case 'phone_busy':
      return tw('Бұл нөмір басқа адамда тіркелген', 'Номер уже занят');
    case 'short':
      return tw('Құпиясөз тым қысқа', 'Пароль слишком короткий');
    case 'company_expired':
      return tw('Компанияның төлем мерзімі бітті', 'Срок оплаты компании истёк');
    default:
      return '${tw('Қате шықты', 'Произошла ошибка')} ($c)';
  }
}
