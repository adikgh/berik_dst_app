import 'package:flutter/material.dart';

import '../api.dart';
import '../look.dart';
import '../notify.dart';
import '../push.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';

const _icons = {'order': Fal.receipt, 'cancel': Fal.ban, 'courier': Fal.motorcycle, 'task': Fal.tasks, 'req': Fal.inbox, 'att': Fal.userClock, 'pay': Fal.wallet, 'report': Fal.chartLine};

(String, String) _kind(String k) => switch (k) {
      'order' => (tw('Жаңа тапсырыс', 'Новый заказ', 'New order', 'Yangi buyurtma', 'Жаңы буйрутма'), tw('Түскенде және дайын болғанда', 'Когда поступил и когда готов', 'When it comes in and when it is ready', 'Tushganda va tayyor bo‘lganda', 'Түшкөндө жана даяр болгондо')),
      'cancel' => (tw('Жабылған тапсырыс', 'Отменённый заказ', 'Cancelled order', 'Bekor qilingan buyurtma', 'Жокко чыккан буйрутма'), ''),
      'courier' => (tw('Маған берілген тапсырыс', 'Назначенный мне заказ', 'Order given to me', 'Menga berilgan buyurtma', 'Мага берилген буйрутма'), ''),
      'task' => (tw('Тапсырма', 'Задачи', 'Tasks', 'Vazifalar', 'Тапшырма'), tw('Берілгені, орындалғаны, мерзімі өткені', 'Дана, выполнена, просрочена', 'Given, done, overdue', 'Berilgani, bajarilgani, muddati o‘tgani', 'Берилгени, аткарылганы, мөөнөтү өткөнү')),
      'req' => (tw('Өтініш', 'Заявки', 'Requests', 'Arizalar', 'Арыздар'), tw('Жаңасы және оның жауабы', 'Новые и ответы на них', 'New ones and their answers', 'Yangisi va uning javobi', 'Жаңысы жана анын жообу')),
      'att' => (tw('Келу-кету', 'Приход и уход', 'Attendance', 'Kelish-ketish', 'Келүү-кетүү'), tw('Смена басталды, кешікті, келмеді, белгілеу ұмытылды', 'Начало смены, опоздание, не пришёл, забыл отметиться', 'Shift start, late, absent, forgot to mark', 'Smena boshlandi, kechikdi, kelmadi, belgilash unutildi', 'Смена башталды, кечикти, келген жок, белгилөө унутулду')),
      'pay' => (tw('Жалақы', 'Зарплата', 'Salary', 'Ish haqi', 'Айлык'), tw('Берілді, аванс, бонус, штраф', 'Выдача, аванс, бонус, штраф', 'Payout, advance, bonus, fine', 'Berildi, avans, bonus, jarima', 'Берилди, аванс, бонус, айып')),
      _ => (tw('Күннің қорытындысы', 'Итог дня', 'Daily summary', 'Kun yakuni', 'Күндүн жыйынтыгы'), tw('Таңғы 09:00-де, кешегі күн', 'В 09:00 утра за вчера', 'At 09:00 for the day before', 'Ertalab 09:00 da, kechagi kun', 'Таңкы 09:00дө, кечээки күн')),
    };

String _ago(int at) {
  final d = DateTime.fromMillisecondsSinceEpoch(at * 1000), n = DateTime.now();
  return ymd(d) == ymd(n) ? hm(at) : '${dayMonth(d)}, ${hm(at)}';
}

/// Хабарламалар: тізімі және қай түрі келетінін таңдау (berik_adm: api/push.php)
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});
  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  Map<String, dynamic>? _d;
  List<Map<String, dynamic>> _l = [];
  Object? _err;
  bool _busy = false, _more = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([int before = 0]) async {
    if (_busy) return;
    _busy = true;
    try {
      final d = await Api.i.get('notes', {if (before > 0) 'before': '$before'});
      if (!mounted) return;
      setState(() {
        final l = List<Map<String, dynamic>>.from(d['list'] as List);
        _l = before > 0 ? [..._l, ...l] : l;
        _more = d['more'] == true;
        _d = d;
        _err = null;
      });
      if (before == 0) Notifier.i.seen();
    } catch (e) {
      if (mounted) setState(() => _err = e);
    } finally {
      _busy = false;
    }
  }

  Future<void> _set() async {
    await showSheet<void>(context, (_) => _Kinds(_d!));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tw('Хабарламалар', 'Уведомления', 'Notifications', 'Xabarlar', 'Билдирүүлөр'))),
        body: _d == null
            ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: listPad(context), children: [
                  Panel(
                    onTap: _set,
                    child: Row(children: [
                      Ico(Fal.cog, size: 20, color: kGreenH),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tw('Қай хабарлама келсін', 'Какие уведомления получать', 'Which notifications to get', 'Qaysi xabarlar kelsin', 'Кайсы билдирүүлөр келсин'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          Text(
                              Push.i.live
                                  ? tw('Программа жабық тұрса да келеді', 'Приходят, даже когда программа закрыта', 'They arrive even when the app is closed', 'Ilova yopiq bo‘lsa ham keladi', 'Программа жабык болсо да келет')
                                  : tw('Әзірге программа ашық тұрғанда ғана келеді', 'Пока приходят, только когда программа открыта', 'For now they arrive only while the app is open', 'Hozircha faqat ilova ochiq turganda keladi', 'Азырынча программа ачык турганда гана келет'),
                              style: TextStyle(fontSize: 13, color: kMuted)),
                        ]),
                      ),
                      Ico(Far.chevronRight, size: 13, color: kMuted),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  if (_l.isEmpty)
                    EmptyBox(Far.bell, tw('Хабарлама жоқ', 'Уведомлений нет', 'No notifications', 'Xabar yo‘q', 'Билдирүү жок'))
                  else
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(children: [
                        for (final (i, n) in _l.indexed) ...[if (i > 0) Divider(height: 1, indent: 68, endIndent: 16, color: kLine), _row(n)],
                      ]),
                    ),
                  if (_more) Padding(padding: const EdgeInsets.only(top: 10), child: OutlinedButton(onPressed: () => _load((_l.last['id'] as num).toInt()), child: Text(tw('Тағы көрсету', 'Показать ещё', 'Show more', 'Yana ko‘rsatish', 'Дагы көрсөтүү')))),
                ]),
              ),
      );

  Widget _row(Map<String, dynamic> n) {
    final fresh = n['new'] == true, red = n['kind'] == 'cancel', go = '${n['go']}';
    return InkWell(
      onTap: go.isEmpty ? null : () => Notifier.i.open(go),
      child: Container(
        color: fresh ? kGreenBg.withValues(alpha: .55) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: red ? kRedBg : kPill, borderRadius: BorderRadius.circular(12)), child: Center(child: Ico(_icons[n['kind']] ?? Far.bell, size: 18, color: red ? kRed : kGreenH))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${n['title']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              if ('${n['body']}'.isNotEmpty) Text('${n['body']}', style: TextStyle(fontSize: 14, height: 1.35, color: kText2)),
              const SizedBox(height: 2),
              Text(_ago((n['at'] as num).toInt()), style: TextStyle(fontSize: 12, color: kMuted)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Kinds extends StatefulWidget {
  final Map<String, dynamic> d;
  const _Kinds(this.d);
  @override
  State<_Kinds> createState() => _KindsState();
}

class _KindsState extends State<_Kinds> {
  late final _off = {...List<String>.from(widget.d['off'] as List)};

  Future<void> _set(String k, bool on) async {
    void put(bool v) {
      setState(() => v ? _off.remove(k) : _off.add(k));
      widget.d['off'] = _off.toList();
    }

    put(on);
    try {
      await Api.i.post('push_set', {'kind': k, 'on': on});
    } catch (e) {
      if (!mounted) return;
      put(!on);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
  }

  @override
  Widget build(BuildContext context) => SheetBox(title: tw('Қай хабарлама келсін', 'Какие уведомления получать', 'Which notifications to get', 'Qaysi xabarlar kelsin', 'Кайсы билдирүүлөр келсин'), children: [
        for (final k in List<String>.from(widget.d['kinds'] as List))
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: kGreen,
            secondary: SizedBox(width: 28, child: Center(child: Ico(_icons[k] ?? Far.bell, size: 19, color: kGreenH))),
            title: Text(_kind(k).$1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            subtitle: _kind(k).$2.isEmpty ? null : Text(_kind(k).$2, style: TextStyle(fontSize: 13, color: kMuted)),
            value: !_off.contains(k),
            onChanged: (v) => _set(k, v),
          ),
      ]);
}
