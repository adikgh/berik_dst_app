import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../native.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';

/// Курьер: тек өз жеткізулері. Алдым → Жолда → Тапсырдым (немен алды) не Бас тартты.
class CourierScreen extends StatelessWidget {
  const CourierScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(tw('Жеткізу', 'Доставка'), style: const TextStyle(fontWeight: FontWeight.w800)),
            bottom: TabBar(tabs: [Tab(text: tw('Жеткізу керек', 'К доставке')), Tab(text: tw('Орындалған', 'Выполненные'))]),
          ),
          body: const TabBarView(children: [_MyList(false), _MyList(true)]),
        ),
      );
}

class _MyList extends StatefulWidget {
  final bool history;
  const _MyList(this.history);

  @override
  State<_MyList> createState() => _MyListState();
}

class _MyListState extends State<_MyList> with AutomaticKeepAliveClientMixin {
  Map<String, dynamic>? _d;
  Object? _err;
  String _day = '';
  bool _busy = false;

  @override
  bool get wantKeepAlive => true;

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
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tw('№ ${o['number']} тапсырылды ма?', 'Заказ № ${o['number']} вручён?')),
          content: Text(tw('Төлемі алдын ала жасалған, ақша алмайсыз.', 'Оплачено заранее, деньги брать не нужно.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tw('Болдырмау', 'Отмена'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tw('Тапсырдым', 'Вручил'))),
          ],
        ),
      );
      if (ok == true) await _post('my_done', {'id': o['id']});
      return;
    }
    final r = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true, showDragHandle: true, backgroundColor: Colors.white, builder: (_) => _PaySheet(o, rest));
    if (r != null) await _post('my_done', {'id': o['id'], ...r});
  }

  Future<void> _refuse(Map<String, dynamic> o) async {
    final r = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true, showDragHandle: true, backgroundColor: Colors.white, builder: (_) => _RefuseSheet(o));
    if (r != null) await _post('my_refuse', {'id': o['id'], ...r});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_d == null) return Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load));
    final l = List<Map<String, dynamic>>.from(_d!['orders'] as List);
    final s = _d!['sum'] as Map<String, dynamic>;
    final take = [for (final o in l) if (o['can_take'] == true) (o['id'] as num).toInt()];
    final route = [for (final o in l) if ('${o['address']}'.isNotEmpty) (o['id'] as num).toInt()];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: listPad(context), children: [
        if (widget.history)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(onPressed: _pickDay, icon: const Icon(Icons.calendar_month_outlined), label: Text(dmy('${_d!['day']}'))),
          ),
        if (_d!['queue'] != null) Padding(padding: EdgeInsets.only(bottom: l.isEmpty ? 0 : 12), child: _queue(_d!['queue'] as Map<String, dynamic>)),
        if (l.isNotEmpty) _sum(s),
        if (!widget.history && take.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FilledButton(onPressed: _busy ? null : () => _post('my_take', {'ids': take}), child: Text(tw('Барлығын алдым · ${take.length}', 'Забрал все · ${take.length}'))),
          )
        else if (!widget.history && route.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FilledButton.icon(onPressed: _busy ? null : () => _route(route), icon: const Icon(Icons.route_outlined), label: Text(tw('Маршрут құру · ${route.length}', 'Построить маршрут · ${route.length}'))),
          ),
        if (l.isEmpty) SizedBox(height: 320, child: EmptyBox(Icons.two_wheeler, tw('Тапсырыс жоқ', 'Заказов нет'))),
        for (final o in l) ...[const SizedBox(height: 12), _card(o)],
      ]),
    );
  }

  Widget _queue(Map<String, dynamic> q) {
    final st = '${q['st']}';
    final (String big, String small) = switch (st) {
      'queue' => (
          tw('Кезектегі орныңыз: ${q['pos']}', 'Ваше место в очереди: ${q['pos']}'),
          (q['pos'] as num) == 1 ? tw('Келесі тапсырыс сізге беріледі', 'Следующий заказ ваш') : tw('Барлығы ${q['total']} курьер кезекте', 'Всего в очереди: ${q['total']}')
        ),
      'load' => (tw('Тапсырыс берілді', 'Заказ назначен'), tw('Алып, «Алдым» басыңыз', 'Заберите и нажмите «Забрал»')),
      'road' => (tw('Жолдасыз', 'Вы в пути'), tw('Бәрін тапсырып қайтқанда кезектің соңына тұрасыз', 'Когда всё вручите и вернётесь, встанете в конец очереди')),
      'back' => (tw('Кезекте емессіз', 'Вы не в очереди'), tw('Жұмыс орнына қайтқанда кезекке тұрасыз', 'Встанете в очередь, когда вернётесь')),
      _ => (tw('Смена ашылмаған', 'Смена не открыта'), tw('«Жұмыс» бөлімінде «Келдім» басыңыз, бірден кезекке тұрасыз', 'Нажмите «Пришёл» в разделе «Работа», и вы в очереди')),
    };
    return Card(
      color: st == 'queue' ? const Color(0xFFE6F6EF) : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(big, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(small, style: const TextStyle(color: Colors.black54)),
          if (st == 'back') ...[const SizedBox(height: 12), FilledButton(onPressed: _busy ? null : _join, child: Text(tw('Қайттым, кезекке тұру', 'Вернулся, встать в очередь')))],
        ]),
      ),
    );
  }

  Widget _sum(Map<String, dynamic> s) {
    final cash = (s['cash'] as num).toInt();
    Widget c(String k, String v, [Color? clr]) => Expanded(
          child: Column(children: [
            FittedBox(child: Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: clr))),
            const SizedBox(height: 2),
            Text(k, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        child: Row(children: [
          c(tw('тапсырыс', 'заказов'), '${s['n']}'),
          c(tw('жеткізу ақысы', 'за доставку'), money(s['delivery'] as num)),
          if (widget.history) c(cash < 0 ? tw('кассадан аласыз', 'получите из кассы') : tw('кассаға', 'в кассу'), money(cash.abs()), cash < 0 ? const Color(0xFFC93A3A) : kGreen),
        ]),
      ),
    );
  }

  Widget _card(Map<String, dynamic> o) => OrderCard(
        order: o,
        sort: widget.history ? 'history' : 'road',
        mine: true,
        onChanged: _load,
        actions: [
          if (o['can_take'] == true) FilledButton(onPressed: _busy ? null : () => _post('my_take', {'id': o['id']}), child: Text(tw('Алдым', 'Забрал'))),
          if (o['can_done'] == true) ...[
            FilledButton(onPressed: _busy ? null : () => _done(o), child: Text(tw('Тапсырдым', 'Вручил'))),
            const SizedBox(height: 4),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFC93A3A)),
              onPressed: _busy ? null : () => _refuse(o),
              child: Text(tw('Клиент бас тартты', 'Клиент отказался')),
            ),
          ],
        ],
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
    return SheetBox(title: tw('Немен төледі?', 'Чем оплатил?'), children: [
      Text('№ ${widget.o['number']} · ${money(widget.rest)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: kGreen)),
      const SizedBox(height: 16),
      if (!_mix) ...[
        FilledButton(onPressed: () => Navigator.pop(context, {'method': 'cash'}), child: Text(tw('Қолма-қол', 'Наличные'))),
        const SizedBox(height: 10),
        FilledButton(onPressed: () => Navigator.pop(context, {'method': 'kaspi'}), child: const Text('Kaspi')),
        const SizedBox(height: 10),
        OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)), onPressed: () => setState(() => _mix = true), child: Text(tw('Аралас', 'Смешанно'))),
      ] else ...[
        TextField(
          controller: _c,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [digits],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tw('Қолма-қол бөлігі, ₸', 'Наличными, ₸'), helperText: ok ? 'Kaspi: ${money(widget.rest - cash)}' : null),
        ),
        const SizedBox(height: 14),
        FilledButton(onPressed: ok ? () => Navigator.pop(context, {'method': 'mix', 'cash': cash}) : null, child: Text(tw('Тапсырдым', 'Вручил'))),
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
  Widget build(BuildContext context) => SheetBox(title: tw('Клиент бас тартты', 'Клиент отказался'), children: [
        TextField(controller: _r, autofocus: true, maxLength: 255, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: tw('Себебі', 'Причина'))),
        const SizedBox(height: 10),
        TextField(controller: _k, keyboardType: TextInputType.number, inputFormatters: [digits], decoration: InputDecoration(labelText: tw('Бізде қалған сома, ₸', 'Осталось у нас, ₸'))),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC93A3A)),
          onPressed: _r.text.trim().isEmpty ? null : () => Navigator.pop(context, {'reason': _r.text.trim(), 'kept': int.tryParse(_k.text) ?? 0}),
          child: Text(tw('Бас тартуды жазу', 'Записать отказ')),
        ),
      ]);
}
