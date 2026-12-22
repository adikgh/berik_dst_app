import 'package:flutter/material.dart';

import '../api.dart';
import '../main.dart';
import '../notify.dart';
import '../t.dart';
import '../widgets/glass_bar.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import '../widgets/fa.dart';

/// Директордың басты беті: сатылым, пайда, төлем түрлері (админдегі Статистиканың қысқасы)
class StatScreen extends StatefulWidget {
  const StatScreen({super.key});

  @override
  State<StatScreen> createState() => _StatScreenState();
}

class _StatScreenState extends State<StatScreen> {
  static const _modes = ['d', 'w', 'm', 'y'];
  Map<String, dynamic>? _d;
  Object? _err;
  int _mode = 0;
  String _day = '';
  bool _busy = false;
  int _ver = -1;

  @override
  void initState() {
    super.initState();
    _load();
    Notifier.i.addListener(_onPoll);
  }

  @override
  void dispose() {
    Notifier.i.removeListener(_onPoll);
    super.dispose();
  }

  void _onPoll() {
    if (_ver != Notifier.i.version && _d?['cur'] == true && !_busy) _load();
  }

  Future<void> _load() async {
    _ver = Notifier.i.version;
    final mode = _mode, day = _day;
    setState(() => _busy = true);
    try {
      final d = await Api.i.get('stat', {'mode': _modes[mode], if (day.isNotEmpty) 'day': day});
      // бұл арада басқа кезең таңдалса, ескі жауап керек емес
      if (!mounted || mode != _mode || day != _day) return;
      setState(() {
        _d = d;
        _err = null;
        _busy = false;
      });
    } catch (e) {
      if (mounted && mode == _mode && day == _day) {
        setState(() {
          _err = e;
          _busy = false;
        });
      }
    }
  }

  void _go(int step) {
    final d = DateTime.parse('${_d!['from']}');
    final n = switch (_mode) {
      0 => DateTime(d.year, d.month, d.day + step),
      1 => DateTime(d.year, d.month, d.day + 7 * step),
      2 => DateTime(d.year, d.month + step),
      _ => DateTime(d.year + step),
    };
    _day = ymd(n);
    _load();
  }

  Future<void> _pick() async {
    final d = await showDatePicker(context: context, initialDate: DateTime.parse('${_d!['from']}'), firstDate: DateTime(2023), lastDate: DateTime.now());
    if (d == null) return;
    _day = ymd(d);
    _load();
  }

  String get _title {
    final f = DateTime.parse('${_d!['from']}');
    final t = DateTime.parse('${_d!['to']}');
    final cur = _d!['cur'] == true;
    const kz = ['қаңтар', 'ақпан', 'наурыз', 'сәуір', 'мамыр', 'маусым', 'шілде', 'тамыз', 'қыркүйек', 'қазан', 'қараша', 'желтоқсан'];
    const ru = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
    const ru1 = ['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'];
    final m = Api.i.lang == 'ru' ? ru : kz;
    switch ('${_d!['mode']}') {
      case 'd':
        return '${f.day} ${m[f.month - 1]}${cur ? tw(', бүгін', ', сегодня') : ' ${f.year}'}';
      case 'w':
        return '${f.day}${f.month == t.month ? '' : ' ${m[f.month - 1]}'} – ${t.day} ${m[t.month - 1]}';
      case 'm':
        return Api.i.lang == 'ru' ? '${ru1[f.month - 1]} ${f.year}' : '${kz[f.month - 1][0].toUpperCase()}${kz[f.month - 1].substring(1)} ${f.year}';
      default:
        return tw('${f.year} жыл', '${f.year} год');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(tw('Статистика', 'Статистика'))),
      body: d == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : RetryBox(_err!, _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: listPad(context), children: [
                SubMenu([(tw('Күн', 'День'), 0), (tw('Апта', 'Неделя'), 0), (tw('Ай', 'Месяц'), 0), (tw('Жыл', 'Год'), 0)], _mode, (i) {
                  _mode = i;
                  _day = '';
                  _load();
                }),
                const SizedBox(height: 6),
                Row(children: [
                  IconButton(onPressed: () => _go(-1), icon: const Ico(Far.chevronLeft), tooltip: tw('Алдыңғы', 'Назад')),
                  Expanded(child: TextButton(onPressed: _pick, child: Text(_title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1C1F1D))))),
                  IconButton(onPressed: d['cur'] == true ? null : () => _go(1), icon: const Ico(Far.chevronRight), tooltip: tw('Келесі', 'Вперёд')),
                ]),
                const SizedBox(height: 6),
                if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(errText(_err!), textAlign: TextAlign.center, style: const TextStyle(color: kRed))),
                AnimatedOpacity(
                  opacity: _busy ? .5 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _cards(d)),
                ),
              ]),
            ),
    );
  }

  List<Widget> _cards(Map<String, dynamic> d) {
    final sum = d['sum'] as num;
    final prev = (d['prev'] as Map)['sum'] as num;
    final net = d['net'] as Map<String, dynamic>?;
    final pct = prev > 0 ? ((sum - prev) / prev * 100).round() : null;
    Widget two(Widget a, Widget b) => Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]));
    return [
      // «Жалпы сумма» вебтегідей жасыл карта
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tw('Жалпы сумма', 'Общая сумма'), style: const TextStyle(fontSize: 15, color: Color(0xE6FFFFFF))),
              FittedBox(child: Text(money(sum), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w600, height: 1.2, color: Colors.white))),
              if (pct != null)
                Text(tw('${pct > 0 ? '+' : ''}$pct%, алдыңғысы ${money(prev)}', '${pct > 0 ? '+' : ''}$pct%, раньше ${money(prev)}'), style: const TextStyle(fontSize: 14, color: Colors.white)),
            ]),
          ),
          const Ico(Fal.wallet, size: 26, color: Color(0xCCFFFFFF)),
        ]),
      ),
      two(_kpi(Fal.receipt, tw('Тапсырыс', 'Заказы'), '${d['n']}'), _kpi(Fal.shoppingBasket, tw('Орташа чек', 'Средний чек'), money(d['avg'] as num))),
      if (net == null)
        two(_kpi(Fal.ban, tw('Бас тарту', 'Отказы'), '${d['off']}'), const SizedBox.shrink())
      else ...[
        two(_kpi(Fal.ban, tw('Бас тарту', 'Отказы'), '${d['off']}'), _kpi(Fal.syncAlt, tw('Айналым', 'Оборот'), money(net['sales'] as num))),
        two(_kpi(Fal.coins, tw('Шығын', 'Расходы'), money(net['cost'] as num)),
            _kpi(Fal.chartLine, tw('Таза пайда', 'Чистая прибыль'), money(net['net'] as num), color: (net['net'] as num) < 0 ? kRed : kGreenInk)),
        if (net['filled'] != true)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(tw('ОПиУ-да шығын толық жазылмаған', 'Расходы в ОПиУ заполнены не полностью'), style: const TextStyle(fontSize: 13, color: kMuted)),
          ),
      ],
      _list(tw('Тапсырыс түрлері', 'Типы заказов'), [for (final t in d['types'] as List) ('${t['name']} · ${t['n']}', t['s'] as num)]),
      _list(tw('Төлем', 'Оплата'), [for (final p in d['pays'] as List) ('${p['name']}', p['s'] as num)]),
    ];
  }

  Widget _kpi(IconData i, String k, String v, {Color? color}) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: kMuted))),
              Ico(i, size: 16, color: kGreenH),
            ]),
            const SizedBox(height: 4),
            FittedBox(child: Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: color))),
          ]),
        ),
      );

  Widget _line(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400))),
          Text(v, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _list(String title, List<(String, num)> l) {
    if (l.isEmpty) return const SizedBox.shrink();
    final max = l.fold<num>(1, (a, x) => x.$2 > a ? x.$2 : a);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            for (final x in l) ...[
              _line(x.$1, money(x.$2)),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: (x.$2 / max).clamp(0, 1).toDouble(), minHeight: 5, color: kGreen, backgroundColor: kLine),
              ),
              const SizedBox(height: 6),
            ],
          ]),
        ),
      ),
    );
  }
}
