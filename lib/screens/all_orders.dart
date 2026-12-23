import 'dart:async';

import 'package:flutter/material.dart';

import '../look.dart';
import '../api.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';

/// Тапсырыстар: вебтегі бет (berik_adm: orders/index.php). Жоғарыда ақшасы (тек директорға), күні, түрі, ашық / жабық, іздеу,
/// астында тапсырыс карточкалары 30-дан жүктеледі
class AllOrdersScreen extends StatefulWidget {
  const AllOrdersScreen({super.key});

  @override
  State<AllOrdersScreen> createState() => _AllOrdersScreenState();
}

class _AllOrdersScreenState extends State<AllOrdersScreen> {
  static const _states = ['open', 'closed', 'all'];
  Map<String, dynamic>? _d;
  List<Map<String, dynamic>> _list = const [];
  Object? _err;
  String _q = '', _day = '';
  int _st = 0, _type = 0, _ver = -1, _ask = 0;
  bool _more = false, _loading = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_onPoll);
  }

  @override
  void dispose() {
    _wait?.cancel();
    Notifier.i.removeListener(_onPoll);
    super.dispose();
  }

  void _onPoll() {
    if (_ver != Notifier.i.version) _load();
  }

  Future<Map<String, dynamic>> _get(int from) => Api.i.get('all', {
        'full': '1',
        'from': '$from',
        'st': _states[_st],
        if (_day.isNotEmpty) 'day': _day,
        if (_type > 0) 'type': '$_type',
        if (_q.trim().isNotEmpty) 'q': _q.trim(),
      });

  Future<void> _load() async {
    _ver = Notifier.i.version;
    final n = ++_ask;
    try {
      final d = await _get(0);
      if (!mounted || n != _ask) return; // бұл арада басқа сүзгі таңдалды
      setState(() {
        _d = d;
        _list = List<Map<String, dynamic>>.from(d['orders'] as List);
        _more = d['more'] == true;
        _err = null;
      });
    } catch (e) {
      if (mounted && n == _ask) setState(() => _err = e);
    }
  }

  Future<void> _next() async {
    if (_loading || !_more) return;
    _loading = true;
    final n = _ask;
    try {
      final d = await _get(_list.length);
      if (mounted && n == _ask) {
        final have = {for (final o in _list) o['id']};
        setState(() {
          _list = [..._list, for (final o in List<Map<String, dynamic>>.from(d['orders'] as List)) if (!have.contains(o['id'])) o];
          _more = d['more'] == true;
        });
      }
    } catch (_) {
      if (mounted && n == _ask) setState(() => _more = false);
    }
    _loading = false;
  }

  void _set(VoidCallback f) {
    setState(f);
    _load();
  }

  Future<void> _pick() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.parse('${_d!['day']}'), firstDate: DateTime(2023), lastDate: DateTime.parse('${_d!['today']}'));
    if (d != null && mounted) _set(() => _day = ymd(d));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tw('Тапсырыстар', 'Заказы', 'Orders', 'Buyurtmalar', 'Буйрутмалар'))),
        body: _d == null
            ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView.builder(
                  padding: listPad(context, all: 14).copyWith(top: 0),
                  itemCount: 1 + (_list.isEmpty ? 1 : _list.length) + (_more ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i == 0) return _head(_d!);
                    if (_list.isEmpty) {
                      return EmptyBox(Fal.receipt, _q.trim().isEmpty ? tw('Тапсырыс жоқ', 'Заказов нет', 'No orders', 'Buyurtma yo‘q', 'Буйрутма жок') : tw('Табылмады', 'Не найдено', 'Nothing found', 'Topilmadi', 'Табылган жок'));
                    }
                    if (i > _list.length) {
                      WidgetsBinding.instance.addPostFrameCallback((_) => _next());
                      return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
                    }
                    final o = _list[i - 1];
                    return Padding(padding: const EdgeInsets.only(bottom: 10), child: OrderCard(key: ValueKey(o['id']), order: o, sort: 'all', onChanged: _load));
                  },
                ),
              ),
      );

  static const _icons = {1: Far.car, 2: Far.walking, 3: Far.backpack, 4: Far.utensils};

  Widget _head(Map<String, dynamic> d) {
    final s = d['sum'] as Map<String, dynamic>?, types = List<Map<String, dynamic>>.from(d['types'] as List);
    final open = (d['open'] as num).toInt(), closed = (d['closed'] as num).toInt(), now = d['day'] == d['today'];
    final day = DateTime.parse('${d['day']}');
    String to(int n) => ymd(DateTime(day.year, day.month, day.day + n));
    Widget arrow(IconData i, String t, VoidCallback? f) => Semantics(
          button: true,
          label: t,
          child: InkWell(borderRadius: BorderRadius.circular(10), onTap: f, child: SizedBox(width: 40, height: 40, child: Center(child: Ico(i, size: 14, color: f == null ? kFaint : kInk)))),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (s != null) ...[
          ..._sums(s),
          Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Container(height: 1, color: kLine)),
        ],
        Panel(
          pad: const EdgeInsets.all(4),
          child: Row(children: [
            arrow(Far.chevronLeft, tw('Алдыңғы күн', 'Предыдущий день', 'Previous day', 'Oldingi kun', 'Мурунку күн'), () => _set(() => _day = to(-1))),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _pick,
                child: SizedBox(
                  height: 40,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(children: [
                        Ico(Fal.calendarCheck, size: 17, color: kGreenH),
                        const SizedBox(width: 8),
                        Text('${dayMonth(day)}, ${wdShort(day)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            arrow(Far.chevronRight, tw('Келесі күн', 'Следующий день', 'Next day', 'Keyingi kun', 'Кийинки күн'), now ? null : () => _set(() => _day = to(1))),
            const SizedBox(width: 4),
            Material(
              color: now ? kGreenBg : kPill,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: now ? null : () => _set(() => _day = ''),
                child: Container(height: 40, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.center, child: Text(tw('Бүгін', 'Сегодня', 'Today', 'Bugun', 'Бүгүн'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: now ? kGreenH : kInk))),
              ),
            ),
          ]),
        ),
        if (types.length > 1) ...[const SizedBox(height: 8), _typeRow(types)],
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) {
            _q = v;
            _wait?.cancel();
            _wait = Timer(const Duration(milliseconds: 350), _load);
          },
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(prefixIcon: Ico(Far.search, size: 16, color: kMuted), hintText: tw('Нөмірі, телефон не мекенжай', 'Номер, телефон или адрес', 'Number, phone or address', 'Raqam, telefon yoki manzil', 'Номер, телефон же дарек'), isDense: true),
        ),
        const SizedBox(height: 8),
        SubMenu(
          [(tw('Ашық', 'Открытые', 'Open', 'Ochiq', 'Ачык'), open), (tw('Жабық', 'Закрытые', 'Closed', 'Yopiq', 'Жабык'), closed), (tw('Бәрі', 'Все', 'All', 'Hammasi', 'Баары'), open + closed)],
          _st,
          (i) => _set(() => _st = i),
        ),
      ]),
    );
  }

  /// Аз болса ұзын тілде сәл кішірейіп сыяды (жазу қиылмасын), көп болса бүйірге сырғиды
  static Widget _fit(bool few, Widget child) => few ? FittedBox(fit: BoxFit.scaleDown, child: child) : SingleChildScrollView(scrollDirection: Axis.horizontal, child: child);

  /// Жеткізу, Өзімен, ...: белгісі бар жолақ
  Widget _typeRow(List<Map<String, dynamic>> types) => Panel(
        pad: const EdgeInsets.all(4),
        child: LayoutBuilder(
          builder: (_, box) => _fit(
            types.length < 3,
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (final (id, icon, name) in [(0, Far.layerGroup, tw('Бәрі', 'Все', 'All', 'Hammasi', 'Баары')), for (final t in types) ((t['id'] as num).toInt(), _icons[t['id']] ?? Far.car, '${t['name']}')])
                  Semantics(
                    button: true,
                    selected: _type == id,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _type == id ? null : _set(() => _type = id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(color: _type == id ? kGreenBg : kGreenBg.withValues(alpha: 0), borderRadius: BorderRadius.circular(10)),
                        child: Row(children: [
                          Ico(icon, size: 16, color: _type == id ? kGreenH : kInk),
                          const SizedBox(width: 7),
                          Text(name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _type == id ? kGreenH : kInk)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );

  List<Widget> _sums(Map<String, dynamic> s) {
    num v(String k) => (s[k] as num?) ?? 0;
    Widget box(String name, num sum, {bool main = false}) => Panel(
          color: main ? kGreen : null,
          pad: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, style: TextStyle(fontSize: 13, height: 1.35, color: main ? const Color(0xD9FFFFFF) : kMuted))),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(money(sum), maxLines: 1, style: TextStyle(fontSize: 19, height: 1.3, fontWeight: FontWeight.w600, color: main ? Colors.white : null))),
          ]),
        );
    // Kaspi QR мен қолма-қол әрқашан, қалғаны бар болса ғана (вебтегідей)
    final l = <(String, num)>[
      ('Kaspi QR', v('qr')),
      (tw('Қолма-қол', 'Наличные', 'Cash', 'Naqd', 'Накталай'), v('cash')),
      for (final x in [
        (tw('Аударым', 'Перевод', 'Transfer', 'O‘tkazma', 'Которуу'), v('transfer')),
        (tw('Жеткізу', 'Доставка', 'Delivery', 'Yetkazish', 'Жеткирүү'), v('delivery')),
        ('RED', v('red')),
        (tw('Акция жеңілдігі', 'Скидка по акции', 'Promo discount', 'Aksiya chegirmasi', 'Акция арзандатуусу'), v('promo')),
        (tw('Предоплата', 'Предоплата', 'Prepayment', 'Oldindan to‘lov', 'Алдын ала төлөм'), v('prepay')),
      ])
        if (x.$2 > 0) x,
    ];
    return [
      box('${tw('Жалпы', 'Итого', 'Total', 'Jami', 'Жалпы')} (${v('n')})', v('total'), main: true),
      for (var i = 0; i < l.length; i += 2) ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: box(l[i].$1, l[i].$2)),
          const SizedBox(width: 10),
          Expanded(child: i + 1 < l.length ? box(l[i + 1].$1, l[i + 1].$2) : const SizedBox()),
        ]),
      ],
    ];
  }
}
