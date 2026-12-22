import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../native.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';

enum CourierPage { list, queue, history }

/// Курьер: «Жеткізу» (Барлығын қабылдау → Тапсырдым), «Кезек» (кім нешінші тұр) және «Тарих» (тапсырылғандары)
class CourierScreen extends StatelessWidget {
  final CourierPage page;
  const CourierScreen({super.key, this.page = CourierPage.list});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(switch (page) {
          CourierPage.list => tw('Жеткізу керек', 'К доставке', 'To deliver', 'Yetkazish kerak', 'Жеткирүү керек'),
          CourierPage.queue => tw('Кезек', 'Очередь', 'Queue', 'Navbat', 'Кезек'),
          CourierPage.history => tw('Тапсырылған', 'Доставлены', 'Delivered', 'Topshirilgan', 'Тапшырылган'),
        })),
        body: _MyList(page),
      );
}

class _MyList extends StatefulWidget {
  final CourierPage page;
  const _MyList(this.page);
  bool get history => page == CourierPage.history;

  @override
  State<_MyList> createState() => _MyListState();
}

class _MyListState extends State<_MyList> {
  Map<String, dynamic>? _d;
  Object? _err;
  String _day = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_load);
  }

  @override
  void dispose() {
    Notifier.i.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await Api.i.get('my', {if (widget.history) 'sort': 'history', if (_day.isNotEmpty) 'day': _day});
      if (!mounted) return;
      setState(() {
        _d = d;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  Future<void> _post(String a, Map<String, dynamic> body) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await Api.i.post(a, body);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _route(List<int> ids) async {
    setState(() => _busy = true);
    try {
      final d = await Api.i.post('my_route', {'ids': ids});
      await openUrl('${d['url']}');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Жұмыс орнына қайтты: телефон өзі байқамаса, батырмамен кезекке тұрады. Сервер орнын тексереді
  Future<void> _join() async {
    setState(() => _busy = true);
    try {
      await Api.i.post('my_queue', await Native.locate());
    } catch (e) {
      final x = e is PlatformException ? ApiError(e.code) : e;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(x))));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: DateTime.parse('${_d!['day']}'), firstDate: DateTime(2024), lastDate: now);
    if (d == null) return;
    _day = ymd(d);
    _load();
  }

  Future<void> _done(Map<String, dynamic> o) async {
    final rest = (o['rest'] as num).toInt();
    if (rest <= 0) {
      final r = await showSheet<bool>(
        context,
        (ctx) => SheetBox(title: tw('№ ${o['number']} тапсырылды ма?', 'Заказ № ${o['number']} доставлен?', 'Order № ${o['number']} delivered?', '№ ${o['number']} topshirildimi?', '№ ${o['number']} тапшырылдыбы?'), children: [
          Text(tw('Төлемі алдын ала жасалған, ақша алмайсыз.', 'Оплачено заранее, деньги брать не нужно.', 'Already paid, do not take money.', 'Oldindan to‘langan, pul olmaysiz.', 'Алдын ала төлөнгөн, акча албайсыз.'), style: const TextStyle(fontSize: 15, color: kText2)),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: () => Navigator.pop(ctx, true), icon: const Ico(Far.check, size: 16), label: Text(tw('Тапсырдым', 'Доставил', 'Delivered', 'Topshirdim', 'Тапшырдым'))),
          const SizedBox(height: 8),
          _RefuseBtn(() => Navigator.pop(ctx, false)),
        ]),
      );
      if (r == true) await _post('my_done', {'id': o['id']});
      if (r == false) await _refuse(o);
      return;
    }
    final r = await showSheet<Map<String, dynamic>>(context, (_) => _PaySheet(o, rest));
    if (r == null) return;
    r['refuse'] == true ? await _refuse(o) : await _post('my_done', {'id': o['id'], ...r});
  }

  Future<void> _refuse(Map<String, dynamic> o) async {
    if (!mounted) return;
    final r = await showSheet<Map<String, dynamic>>(context, (_) => _RefuseSheet(o));
    if (r != null) await _post('my_refuse', {'id': o['id'], ...r});
  }

  @override
  Widget build(BuildContext context) {
    if (_d == null) return Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load));
    if (widget.page == CourierPage.queue) return _queuePage();
    final l = List<Map<String, dynamic>>.from(_d!['orders'] as List);
    final s = _d!['sum'] as Map<String, dynamic>;
    final take = [for (final o in l) if (o['can_take'] == true) (o['id'] as num).toInt()];
    final route = [for (final o in l) if ('${o['address']}'.isNotEmpty) (o['id'] as num).toInt()];
    // Бір орында бір батырма: алдымен «Барлығын қабылдау», бәрі алынған соң «Маршрут құру»
    final big = widget.history
        ? null
        : take.isNotEmpty
            ? _big(Far.checkDouble, tw('Барлығын қабылдау', 'Принять все', 'Accept all', 'Hammasini qabul qilish', 'Баарын кабыл алуу'), take.length, () => _post('my_take', {'ids': take}))
            : (route.length > 1 ? _big(Far.route, tw('Маршрут құру', 'Построить маршрут', 'Build route', 'Marshrut tuzish', 'Маршрут түзүү'), route.length, () => _route(route)) : null);
    return Stack(children: [
      RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.only(bottom: listPad(context).bottom + (big == null ? 0 : 68)), children: [
          _head(s),
          if (_d!['queue'] != null && l.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: _queue(_d!['queue'] as Map<String, dynamic>)),
          if (l.isEmpty)
            Padding(padding: const EdgeInsets.all(12), child: EmptyBox(Fal.inbox, widget.history ? tw('Бұл күні тапсырыс жоқ', 'Заказов в этот день нет', 'No orders on this day', 'Bu kuni buyurtma yo‘q', 'Бул күнү буйрутма жок') : tw('Әзірге тапсырыс жоқ', 'Пока заказов нет', 'No orders yet', 'Hozircha buyurtma yo‘q', 'Азырынча буйрутма жок')))
          else
            for (final o in l) Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: _card(o)),
        ]),
      ),
      if (big != null) Positioned(left: 16, right: 16, bottom: MediaQuery.paddingOf(context).bottom + 10, child: big),
    ]);
  }

  Widget _big(IconData i, String s, int n, VoidCallback f) => FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 54), elevation: 6, shadowColor: const Color(0x660EA768), textStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 16, fontWeight: FontWeight.w600)),
        onPressed: _busy ? null : f,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Ico(i, size: 17),
          const SizedBox(width: 10),
          Text(s),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(10)),
            child: Text('$n', style: const TextStyle(fontSize: 14)),
          ),
        ]),
      );

  /// Кім нешінші тұр, кім жолда
  Widget _queuePage() {
    final q = _d!['queue'] as Map<String, dynamic>?;
    if (q == null) return RefreshIndicator(onRefresh: _load, child: ListView(padding: listPad(context), children: [EmptyBox(Fal.listOl, tw('Кезек қосылмаған', 'Очередь не включена', 'The queue is off', 'Navbat yoqilmagan', 'Кезек күйгүзүлгөн эмес'))]));
    final l = List<Map<String, dynamic>>.from(q['list'] as List? ?? []);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: listPad(context), children: [
        _queue(q),
        if (l.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              for (final (i, x) in l.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16, color: kLine),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  child: Row(children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(color: x['st'] == 'queue' ? kGreenBg : kPill, borderRadius: BorderRadius.circular(10)),
                      child: Center(
                          child: x['st'] == 'queue'
                              ? Text('${x['pos']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: kGreenInk))
                              : Ico(x['st'] == 'load' ? Far.clock : Far.motorcycle, size: 15, color: kMuted)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                    if (x['me'] == true) Padding(padding: const EdgeInsets.only(right: 8), child: Tag(tw('сіз', 'вы', 'you', 'siz', 'сиз'), kGreen)),
                    Text(
                        switch ('${x['st']}') {
                          'queue' => tw('${hm((x['since'] as num).toInt())}-ден', 'с ${hm((x['since'] as num).toInt())}', 'since ${hm((x['since'] as num).toInt())}', '${hm((x['since'] as num).toInt())} dan', '${hm((x['since'] as num).toInt())} баштап'),
                          'load' => tw('тапсырыс алды', 'получил заказ', 'got an order', 'buyurtma oldi', 'буйрутма алды'),
                          'road' => tw('жолда', 'в пути', 'on the way', 'yo‘lda', 'жолдо'),
                          _ => tw('қайтып келеді', 'возвращается', 'coming back', 'qaytmoqda', 'кайтып келатат'),
                        },
                        style: const TextStyle(fontSize: 13, color: kMuted)),
                  ]),
                ),
              ],
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _queue(Map<String, dynamic> q) {
    final st = '${q['st']}';
    final (String big, String small) = switch (st) {
      'queue' => (
          tw('Кезектегі орныңыз: ${q['pos']}', 'Ваше место в очереди: ${q['pos']}', 'Your place in the queue: ${q['pos']}', 'Navbatdagi o‘rningiz: ${q['pos']}', 'Кезектеги ордуңуз: ${q['pos']}'),
          (q['pos'] as num) == 1 ? tw('Келесі тапсырыс сізге беріледі', 'Следующий заказ ваш', 'The next order is yours', 'Keyingi buyurtma sizga beriladi', 'Кийинки буйрутма сизге берилет') : tw('Барлығы ${q['total']} курьер кезекте', 'Всего в очереди: ${q['total']}', 'Couriers in the queue: ${q['total']}', 'Navbatda jami ${q['total']} kuryer', 'Кезекте жалпы ${q['total']} курьер')
        ),
      'load' => (tw('Тапсырыс берілді', 'Заказ назначен', 'Order assigned', 'Buyurtma berildi', 'Буйрутма берилди'), tw('Алып, «Барлығын қабылдау» басыңыз', 'Заберите и нажмите «Принять все»', 'Pick it up and tap “Accept all”', 'Oling va «Hammasini qabul qilish»ni bosing', 'Алып, «Баарын кабыл алуу» басыңыз')),
      'road' => (tw('Жолдасыз', 'Вы в пути', 'You are on the way', 'Yo‘ldasiz', 'Жолдосуз'), tw('Бәрін тапсырып қайтқанда кезектің соңына тұрасыз', 'Когда всё вручите и вернётесь, встанете в конец очереди', 'When everything is delivered and you are back, you join the end of the queue', 'Hammasini topshirib qaytganda navbat oxiriga turasiz', 'Баарын тапшырып кайтканда кезектин аягына турасыз')),
      'back' => (tw('Кезекте емессіз', 'Вы не в очереди', 'You are not in the queue', 'Navbatda emassiz', 'Кезекте эмессиз'), tw('Жұмыс орнына қайтқанда кезекке тұрасыз', 'Встанете в очередь, когда вернётесь', 'You join the queue when you are back at work', 'Ish joyiga qaytganda navbatga turasiz', 'Жумуш ордуна кайтканда кезекке турасыз')),
      _ => (tw('Смена ашылмаған', 'Смена не открыта', 'Shift not started', 'Smena ochilmagan', 'Смена ачылган эмес'), tw('«Жұмыс» бөлімінде сменаны бастаңыз, бірден кезекке тұрасыз', 'Начните смену в разделе «Работа», и вы в очереди', 'Start your shift in “Work” and you join the queue', '«Ish» bo‘limida smenani boshlang, darrov navbatga turasiz', '«Жумуш» бөлүмүндө сменаны баштаңыз, дароо кезекке турасыз')),
    };
    return Card(
      color: st == 'queue' ? kGreenBg : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(big, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(small, style: const TextStyle(color: kMuted)),
          if (st == 'back') ...[const SizedBox(height: 12), FilledButton(onPressed: _busy ? null : _join, child: Text(tw('Қайттым, кезекке тұру', 'Вернулся, встать в очередь', 'I am back, join the queue', 'Qaytdim, navbatga turish', 'Кайттым, кезекке туруу')))],
        ]),
      ),
    );
  }

  /// Беттің басы: күні (Тапсырылғанда) мен қосындылар
  Widget _head(Map<String, dynamic> s) {
    final cash = (s['cash'] as num).toInt();
    Widget c(String k, String v, [Color clr = kGreen]) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: kMuted)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: clr))),
          ]),
        );
    Widget two(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(color: Colors.white, border: Border.symmetric(horizontal: BorderSide(color: kLine))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.history) ...[OutlinedButton.icon(onPressed: _pickDay, icon: const Ico(Far.calendarAlt, size: 17, color: kGreen), label: Text(dmy('${_d!['day']}'))), const SizedBox(height: 10)],
        two(c(tw('Тапсырыс саны', 'Кол-во заказов', 'Orders', 'Buyurtmalar soni', 'Буйрутма саны'), '${s['n']}'), c(tw('Жеткізуге', 'За доставку', 'For delivery', 'Yetkazish uchun', 'Жеткирүүгө'), money(s['delivery'] as num))),
        if (widget.history) ...[
          const SizedBox(height: 10),
          c(cash < 0 ? tw('Кассадан аласыз', 'Получите из кассы', 'You get from the till', 'Kassadan olasiz', 'Кассадан аласыз') : tw('Кассаға', 'В кассу', 'To the till', 'Kassaga', 'Кассага'), money(cash.abs()), cash < 0 ? kRed : kGreen),
        ],
      ]),
    );
  }

  Widget _card(Map<String, dynamic> o) => OrderCard(
        key: ValueKey(o['id']),
        order: o,
        sort: widget.history ? 'history' : 'road',
        mine: true,
        onChanged: _load,
        onDone: o['can_done'] == true && !_busy ? () => _done(o) : null,
      );
}

/// Отказ: вебтегідей «Тапсырдым» терезесінің ішінде
class _RefuseBtn extends StatelessWidget {
  final VoidCallback onTap;
  const _RefuseBtn(this.onTap);
  @override
  Widget build(BuildContext context) => TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: kRed, minimumSize: const Size(0, 46), textStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 15, fontWeight: FontWeight.w600)),
        onPressed: onTap,
        icon: const Ico(Far.times, size: 16),
        label: Text(tw('Клиент бас тартты', 'Клиент отказался', 'Customer refused', 'Mijoz rad etdi', 'Кардар баш тартты')),
      );
}

class _PaySheet extends StatefulWidget {
  final Map<String, dynamic> o;
  final int rest;
  const _PaySheet(this.o, this.rest);

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  bool _mix = false;
  final _c = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final cash = int.tryParse(_c.text) ?? 0;
    final ok = cash > 0 && cash < widget.rest;
    return SheetBox(title: tw('Немен төледі?', 'Чем оплатил?', 'How did they pay?', 'Nima bilan to‘ladi?', 'Эмне менен төлөдү?'), children: [
      Text('№ ${widget.o['number']} · ${money(widget.rest)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: kGreen)),
      const SizedBox(height: 16),
      if (!_mix) ...[
        FilledButton(onPressed: () => Navigator.pop(context, {'method': 'cash'}), child: Text(tw('Қолма-қол', 'Наличные', 'Cash', 'Naqd', 'Накталай'))),
        const SizedBox(height: 10),
        FilledButton(onPressed: () => Navigator.pop(context, {'method': 'kaspi'}), child: const Text('Kaspi')),
        const SizedBox(height: 10),
        OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: () => setState(() => _mix = true), child: Text(tw('Аралас', 'Смешанно', 'Mixed', 'Aralash', 'Аралаш'))),
        const SizedBox(height: 6),
        _RefuseBtn(() => Navigator.pop(context, {'refuse': true})),
      ] else ...[
        TextField(
          controller: _c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [digits],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tw('Қолма-қол бөлігі, ₸', 'Наличными, ₸', 'Cash part, ₸', 'Naqd qismi, ₸', 'Накталай бөлүгү, ₸'), helperText: ok ? 'Kaspi: ${money(widget.rest - cash)}' : null),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: ok ? () => Navigator.pop(context, {'method': 'mix', 'cash': cash}) : null, child: Text(tw('Тапсырдым', 'Вручил', 'Handed over', 'Topshirdim', 'Тапшырдым'))),
      ],
    ]);
  }
}

class _RefuseSheet extends StatefulWidget {
  final Map<String, dynamic> o;
  const _RefuseSheet(this.o);

  @override
  State<_RefuseSheet> createState() => _RefuseSheetState();
}

class _RefuseSheetState extends State<_RefuseSheet> {
  final _r = TextEditingController();
  late final _k = TextEditingController(text: '${(widget.o['prepay'] as num).toInt()}');

  @override
  Widget build(BuildContext context) => SheetBox(title: tw('Клиент бас тартты', 'Клиент отказался', 'Customer refused', 'Mijoz rad etdi', 'Кардар баш тартты'), children: [
        TextField(controller: _r, autofocus: true, maxLength: 255, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: tw('Себебі', 'Причина', 'Reason', 'Sababi', 'Себеби'))),
        const SizedBox(height: 10),
        TextField(controller: _k, keyboardType: TextInputType.number, inputFormatters: [digits], decoration: InputDecoration(labelText: tw('Бізде қалған сома, ₸', 'Осталось у нас, ₸', 'Amount we keep, ₸', 'Bizda qolgan summa, ₸', 'Бизде калган сумма, ₸'))),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kRed),
          onPressed: _r.text.trim().isEmpty ? null : () => Navigator.pop(context, {'reason': _r.text.trim(), 'kept': int.tryParse(_k.text) ?? 0}),
          child: Text(tw('Бас тартуды жазу', 'Записать отказ', 'Record the refusal', 'Rad etishni yozish', 'Баш тартууну жазуу')),
        ),
      ]);
}
