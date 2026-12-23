import 'package:flutter/services.dart';
import 'api.dart';

/// Программа мәтіндері: қазақша (стандарт) және орысша, сайттағы t::w('kz', 'ru') сияқты.
/// Тапсырыс статустары мен төлем атаулары серверден таңдалған тілде келеді.
String tw(String kz, String ru, String en, String uz, String ky) => switch (Api.i.lang) {
      'ru' => ru,
      'en' => en,
      'uz' => uz,
      'ky' => ky,
      _ => kz,
    };

/// 5 тіл, вебтегідей (config/t.php). Мәтін берілмесе қазақшасы шығады
const langs = [('kz', 'ҚАЗ'), ('en', 'ENG'), ('uz', 'UZB'), ('ky', 'KGZ'), ('ru', 'РУС')];

const _mon = {
  'kz': ['қаңтар', 'ақпан', 'наурыз', 'сәуір', 'мамыр', 'маусым', 'шілде', 'тамыз', 'қыркүйек', 'қазан', 'қараша', 'желтоқсан'],
  'ru': ['январь', 'февраль', 'март', 'апрель', 'май', 'июнь', 'июль', 'август', 'сентябрь', 'октябрь', 'ноябрь', 'декабрь'],
  'en': ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
  'uz': ['yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'],
  'ky': ['январь', 'февраль', 'март', 'апрель', 'май', 'июнь', 'июль', 'август', 'сентябрь', 'октябрь', 'ноябрь', 'декабрь'],
};
const _monRu = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
const _wd = {
  'kz': ['Дүйсенбі', 'Сейсенбі', 'Сәрсенбі', 'Бейсенбі', 'Жұма', 'Сенбі', 'Жексенбі'],
  'ru': ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'],
  'en': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
  'uz': ['Dushanba', 'Seshanba', 'Chorshanba', 'Payshanba', 'Juma', 'Shanba', 'Yakshanba'],
  'ky': ['Дүйшөмбү', 'Шейшемби', 'Шаршемби', 'Бейшемби', 'Жума', 'Ишемби', 'Жекшемби'],
};
const _wds = {
  'kz': ['Дс', 'Сс', 'Ср', 'Бс', 'Жм', 'Сб', 'Жс'],
  'ru': ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'],
  'en': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  'uz': ['Du', 'Se', 'Ch', 'Pa', 'Ju', 'Sh', 'Ya'],
  'ky': ['Дш', 'Шш', 'Шр', 'Бш', 'Жм', 'Иш', 'Жк'],
};

/// Лауазымның стандарт атаулары (team/lib.php role_tpl). Компания өзі қойған атау сол күйі шығады
String roleName(Object? v) {
  final s = '${v ?? ''}';
  return switch (s) {
    'Директор' => tw(s, s, 'Director', 'Direktor', s),
    'Админ' => tw(s, s, 'Admin', 'Admin', s),
    'Менеджер' => tw(s, s, 'Manager', 'Menejer', s),
    'Оператор' => tw(s, s, 'Operator', 'Operator', s),
    'Курьер' => tw(s, s, 'Courier', 'Kuryer', s),
    'Раздача' => tw(s, s, 'Dispatch', 'Tarqatish', 'Таратуу'),
    'Повар' => tw(s, s, 'Cook', 'Oshpaz', 'Ашпозчу'),
    'Шеф-повар' => tw(s, s, 'Chef', 'Bosh oshpaz', 'Башкы ашпозчу'),
    'Суши повар' => tw(s, s, 'Sushi cook', 'Sushi oshpaz', 'Суши ашпозчу'),
    'Пицца повар' => tw(s, s, 'Pizza cook', 'Pitsa oshpaz', 'Пицца ашпозчу'),
    'Заготовка' => tw(s, s, 'Prep', 'Tayyorlov', 'Даярдоо'),
    'Тех персонал' => tw(s, s, 'Cleaning staff', 'Texnik xodim', 'Тех кызматкер'),
    'Маркетолог' => tw(s, s, 'Marketer', 'Marketolog', s),
    'Поставщик' => tw(s, s, 'Supplier', 'Yetkazib beruvchi', 'Жеткирүүчү'),
    _ => s,
  };
}

/// «22 желтоқсан»
String dayMonth(DateTime d) => switch (Api.i.lang) {
      'ru' => '${d.day} ${_monRu[d.month - 1]}',
      'uz' || 'ky' => '${d.day}-${_mon[Api.i.lang]![d.month - 1]}',
      _ => '${d.day} ${_mon[Api.i.lang]![d.month - 1]}',
    };

/// «Желтоқсан 2026»
String monthYear(DateTime d) {
  final m = _mon[Api.i.lang]![d.month - 1];
  return '${m[0].toUpperCase()}${m.substring(1)} ${d.year}';
}

String wdFull(DateTime d) => _wd[Api.i.lang]![d.weekday - 1];
String wdShort(DateTime d) => _wds[Api.i.lang]![d.weekday - 1];

/// «22.12 Сс»
String dayWd(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')} ${wdShort(d)}';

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
  return v < 1000 ? '${v.round()} ${tw('м', 'м', 'm', 'daq', 'м')}' : '${(v / 1000).toStringAsFixed(1)} км';
}

/// Минут: «8 сағ 05 мин»
String dur(int min) {
  if (min < 60) return '$min ${tw('мин', 'мин', 'min', 'daq', 'мүн')}';
  final m = min % 60;
  return '${min ~/ 60} ${tw('сағ', 'ч', 'h', 'soat', 'саат')}${m == 0 ? '' : ' ${m.toString().padLeft(2, '0')} ${tw('мин', 'мин', 'min', 'daq', 'мүн')}'}';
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
          'Вы не на рабочем месте: до «${d['place']}» ${meters(d['dist'])}', 'You are not at the work place: ${meters(d['dist'])} to “${d['place']}”', 'Siz ish joyida emassiz: «${d['place']}»gacha ${meters(d['dist'])}', 'Сиз жумуш ордунда эмессиз: «${d['place']}» ордуна чейин ${meters(d['dist'])}');
    case 'no_place':
      return tw('Бастық жұмыс орнын әлі белгілемеген', 'Руководитель ещё не указал рабочее место', 'The boss has not set the work place yet', 'Rahbar ish joyini hali belgilamagan', 'Жетекчи жумуш ордун али белгилей элек');
    case 'no_gps':
      return tw('Орныңыз анықталмады. Ашық жерге шығып, қайта көріңіз', 'Не удалось определить место. Выйдите на открытое место и повторите', 'Could not find your location. Go to an open place and try again', 'Joyingiz aniqlanmadi. Ochiq joyga chiqib, qayta urinib ko‘ring', 'Ордуңуз аныкталган жок. Ачык жерге чыгып, кайра көрүңүз');
    case 'gps_weak':
      return tw('Локация дәл емес. Терезеге жақындап, қайта көріңіз', 'Неточная геолокация. Подойдите к окну и повторите', 'Location is not precise. Move closer to a window and try again', 'Joylashuv aniq emas. Derazaga yaqinlashib, qayta urinib ko‘ring', 'Локация так эмес. Терезеге жакындап, кайра көрүңүз');
    case 'loc_denied':
      return tw('Локацияға рұқсат жоқ. Телефон баптауынан қосыңыз', 'Нет доступа к геолокации. Включите в настройках телефона', 'No access to location. Turn it on in the phone settings', 'Joylashuvga ruxsat yo‘q. Telefon sozlamalaridan yoqing', 'Локацияга уруксат жок. Телефондун жөндөөсүнөн күйгүзүңүз');
    case 'loc_off':
      return tw('Телефонның локациясы өшірулі, қосып қайта көріңіз', 'Геолокация на телефоне выключена, включите и повторите', 'Location is off on the phone, turn it on and try again', 'Telefonda joylashuv o‘chirilgan, yoqib qayta urinib ko‘ring', 'Телефондун локациясы өчүк, күйгүзүп кайра көрүңүз');
    case 'mock':
      return tw('Жалған локация анықталды', 'Обнаружена поддельная геолокация', 'Fake location detected', 'Soxta joylashuv aniqlandi', 'Жасалма локация аныкталды');
    case 'no_face':
      return tw('Алдымен бетіңізді тіркеңіз', 'Сначала зарегистрируйте лицо', 'Register your face first', 'Avval yuzingizni ro‘yxatdan o‘tkazing', 'Адегенде бетиңизди каттаңыз');
    case 'face_retry':
      return tw('Бет анық шықпады. Жарық жерде қайта көріңіз', 'Лицо видно нечётко. Повторите при хорошем свете', 'The face is not clear. Try again in good light', 'Yuz aniq chiqmadi. Yorug‘ joyda qayta urinib ko‘ring', 'Бет так чыккан жок. Жарык жерде кайра көрүңүз');
    case 'face_other':
      return tw('Бет сәйкес келмеді', 'Лицо не совпало', 'The face does not match', 'Yuz mos kelmadi', 'Бет дал келген жок');
    case 'face_wait':
      return tw('Әрекет тым көп болды. 10 минуттан кейін көріңіз', 'Слишком много попыток. Повторите через 10 минут', 'Too many attempts. Try again in 10 minutes', 'Urinishlar juda ko‘p. 10 daqiqadan keyin urinib ko‘ring', 'Аракет өтө көп болду. 10 мүнөттөн кийин көрүңүз');
    case 'face_set':
      return tw('Бетіңіз расталған. Ауыстыру үшін Бастыққа айтыңыз', 'Лицо уже подтверждено. Для замены обратитесь к руководителю', 'Your face is already confirmed. Ask the boss to change it', 'Yuzingiz tasdiqlangan. Almashtirish uchun rahbarga ayting', 'Бетиңиз ырасталган. Алмаштыруу үчүн жетекчиге айтыңыз');
    case 'face_busy':
      return tw('Бұл бет басқа жұмысшыға тіркелген', 'Это лицо зарегистрировано на другого сотрудника', 'This face is registered to another employee', 'Bu yuz boshqa xodimga ro‘yxatga olingan', 'Бул бет башка кызматкерге катталган');
    case 'face_bad':
      return tw('Бет оқылмады, қайта көріңіз', 'Лицо не распознано, повторите', 'The face was not read, try again', 'Yuz o‘qilmadi, qayta urinib ko‘ring', 'Бет окулган жок, кайра көрүңүз');
    case 'no_camera':
      return tw('Камераға рұқсат жоқ. Телефон баптауынан қосыңыз', 'Нет доступа к камере. Включите в настройках телефона', 'No access to the camera. Turn it on in the phone settings', 'Kameraga ruxsat yo‘q. Telefon sozlamalaridan yoqing', 'Камерага уруксат жок. Телефондун жөндөөсүнөн күйгүзүңүз');
    case 'timeout':
      return tw('Уақыт бітті, қайта көріңіз', 'Время вышло, повторите', 'Time is up, try again', 'Vaqt tugadi, qayta urinib ko‘ring', 'Убакыт бүттү, кайра көрүңүз');
    case 'already':
      return tw('Келгеніңіз белгіленген', 'Приход уже отмечен', 'Your arrival is already marked', 'Kelganingiz belgilangan', 'Келгениңиз белгиленген');
    case 'changed':
      return tw('Тапсырыстар жаңа ғана өзгерді. Жаңа санды қарап, қайта қабылдаңыз', 'Заказы только что изменились. Проверьте новые цифры и примите ещё раз', 'Orders have just changed. Check the new numbers and accept again', 'Buyurtmalar hozirgina o‘zgardi. Yangi raqamlarni ko‘rib, qayta qabul qiling', 'Буйрутмалар жаңы эле өзгөрдү. Жаңы санды карап, кайра кабыл алыңыз');
    case 'cash':
      return tw('Қолма-қол сома кассаға тапсыратынынан артық', 'Наличных больше, чем нужно сдать в кассу', 'Cash is more than what is due to the cashbox', 'Naqd summa kassaga topshiriladigandan ko‘p', 'Накталай сумма кассага тапшырчудан көп');
    case 'no_shift':
      return tw('Ашық смена жоқ', 'Нет открытой смены', 'No open shift', 'Ochiq smena yo‘q', 'Ачык смена жок');
    case 'task_other':
      return tw('Бұл тапсырманы басқа адам орындады', 'Задачу уже выполнил другой сотрудник', 'Another person has done this task', 'Bu vazifani boshqa odam bajardi', 'Бул тапшырманы башка адам аткарды');
    case 'amount':
      return tw('Соманы тексеріңіз', 'Проверьте сумму', 'Check the amount', 'Summani tekshiring', 'Сумманы текшериңиз');
    case 'day':
      return tw('Күнін тексеріңіз', 'Проверьте дату', 'Check the date', 'Sanani tekshiring', 'Күнүн текшериңиз');
    case 'text': // серверден дайын мәтін келді
      return e is ApiError ? '${e.data['text']}' : c;
    case 'has_orders':
      return tw('Қолыңызда әлі тапсырыс бар', 'У вас ещё есть заказы', 'You still have orders', 'Qo‘lingizda hali buyurtma bor', 'Колуңузда али буйрутма бар');
    case 'on_shift':
      return tw('Смена ашық. Алдымен «Кеттім» басыңыз', 'Смена открыта. Сначала отметьте «Ушёл»', 'The shift is open. Tap “I’m leaving” first', 'Smena ochiq. Avval «Ketdim»ni bosing', 'Смена ачык. Адегенде «Кеттим» басыңыз');
    case 'why':
      return tw('Себебін таңдаңыз', 'Укажите причину', 'Choose a reason', 'Sababini tanlang', 'Себебин тандаңыз');
    case 'not_found':
      return tw('Табылмады, бетті жаңартыңыз', 'Не найдено, обновите страницу', 'Not found, refresh the page', 'Topilmadi, sahifani yangilang', 'Табылган жок, бетти жаңылаңыз');
    case 'wrong':
      return tw('Нөмір не құпиясөз қате', 'Неверный номер или пароль', 'Wrong number or password', 'Raqam yoki parol noto‘g‘ri', 'Номер же сырсөз туура эмес');
    case 'no_access':
      return tw('Рұқсат жоқ. Бастыққа айтыңыз', 'Нет доступа. Обратитесь к руководителю', 'No access. Tell the boss', 'Ruxsat yo‘q. Rahbarga ayting', 'Уруксат жок. Жетекчиге айтыңыз');
    case 'network':
      return tw('Интернет не сервер жоқ', 'Нет интернета или сервера', 'No internet or server', 'Internet yoki server yo‘q', 'Интернет же сервер жок');
    case 'locked':
      return tw('Бұл тапсырысты енді өзгертуге болмайды', 'Этот заказ уже нельзя изменить', 'This order can no longer be changed', 'Bu buyurtmani endi o‘zgartirib bo‘lmaydi', 'Бул буйрутманы эми өзгөртүүгө болбойт');
    case 'phone':
      return tw('Нөмір 10 саннан тұруы керек', 'Номер должен быть из 10 цифр', 'The number must have 10 digits', 'Raqam 10 ta sondan iborat bo‘lishi kerak', 'Номер 10 сандан турушу керек');
    case 'phone_busy':
      return tw('Бұл нөмір басқа адамда тіркелген', 'Номер уже занят', 'This number is already taken', 'Bu raqam boshqa odamda bor', 'Бул номер башка адамга катталган');
    case 'short':
      return tw('Құпиясөз тым қысқа', 'Пароль слишком короткий', 'The password is too short', 'Parol juda qisqa', 'Сырсөз өтө кыска');
    case 'company_expired':
      return tw('Компанияның төлем мерзімі бітті', 'Срок оплаты компании истёк', 'The company’s payment period has ended', 'Kompaniyaning to‘lov muddati tugagan', 'Компаниянын төлөм мөөнөтү бүттү');
    default:
      return '${tw('Қате шықты', 'Произошла ошибка', 'Something went wrong', 'Xatolik yuz berdi', 'Ката чыкты')} ($c)';
  }
}
