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
class PhoneMask extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('8') || (d.startsWith('7') && d.length > 10)) d = d.substring(1);
    if (d.length > 10) d = d.substring(0, 10);
    var o = '';
    if (d.isNotEmpty) o = '8 (${d.substring(0, d.length < 3 ? d.length : 3)}';
    if (d.length >= 3) o += ') ${d.substring(3, d.length < 6 ? d.length : 6)}';
    if (d.length >= 6) o += '-${d.substring(6, d.length < 8 ? d.length : 8)}';
    if (d.length >= 8) o += '-${d.substring(8)}';
    return TextEditingValue(text: o, selection: TextSelection.collapsed(offset: o.length));
  }
}

/// Маскадағы нөмірдің соңғы 10 саны
String phone10(String s) {
  final d = s.replaceAll(RegExp(r'\D'), '');
  return d.length > 10 ? d.substring(d.length - 10) : d;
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
