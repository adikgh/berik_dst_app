import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../main.dart';
import '../t.dart';
import '../screens/order_detail.dart';
import '../screens/orders.dart';
import 'fa.dart';
import 'ui.dart';

Color hexColor(Object? v, [Color def = const Color(0xFF10A96A)]) {
  final s = '${v ?? ''}'.replaceAll('#', '').trim();
  if (s.length == 6) {
    final n = int.tryParse(s, radix: 16);
    if (n != null) return Color(0xFF000000 | n);
  }
  return def;
}

Future<void> openUrl(String u) async {
  await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
}

/// Курьер таңдау терезесі. Таңдалса тапсырыс серверде өзгереді.
Future<bool> pickCourier(BuildContext context, Map<String, dynamic> o) async {
  List<Map<String, dynamic>> cs;
  try {
    cs = await Couriers.load(force: true); // кезек әр сәт өзгереді
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    return false;
  }
  if (!context.mounted) return false;
  final cur = (o['courier_id'] as num?)?.toInt() ?? 0;
  final r = await showSheet<int>(
    context,
    (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .7),
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 8, 10),
            child: Row(children: [
              Expanded(child: Text(tw('Курьер таңдау', 'Выбрать курьера', 'Choose courier', 'Kuryer tanlash', 'Курьер тандоо'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
              IconBtn(Far.times, tw('Жабу', 'Закрыть', 'Close', 'Yopish', 'Жабуу'), () => Navigator.pop(ctx), size: 38),
              const SizedBox(width: 8),
            ]),
          ),
          if (cur > 0) SheetRow(icon: Far.userTimes, text: tw('Курьерді алып тастау', 'Убрать курьера', 'Remove courier', 'Kuryerni olib tashlash', 'Курьерди алып салуу'), red: true, onTap: () => Navigator.pop(ctx, 0)),
          for (final c in cs)
            SheetRow(
              lead: Avatar('${c['name']}', img: '${c['img'] ?? ''}', size: 38, square: true),
              text: '${c['name']}',
              sub: c['q'] == null ? '' : queueText(c['q'] as Map),
              on: cur == c['id'] || (cur == 0 && (c['q'] as Map?)?['pos'] == 1),
              check: cur == c['id'],
              onTap: () => Navigator.pop(ctx, (c['id'] as num).toInt()),
            ),
          const SizedBox(height: 12),
        ]),
      ),
    ),
  );
  if (r == null || r == cur) return false;
  try {
    await Api.i.post('assign', {'order_id': o['id'], 'courier_id': r});
    return true;
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    return true; // тізім жаңарсын (мысалы курьер жолға шығып кеткен)
  }
}

/// Курьер кезегіндегі күйі (сервер: team/queue_lib.php)
String queueText(Map q) {
  final n = q['n'];
  switch ('${q['st']}') {
    case 'queue':
      return q['pos'] == 1 ? tw('Кезекте бірінші', 'Первый в очереди', 'First in the queue', 'Navbatda birinchi', 'Кезекте биринчи') : tw('Кезектегі орны: ${q['pos']}', 'Место в очереди: ${q['pos']}', 'Place in the queue: ${q['pos']}', 'Navbatdagi o‘rni: ${q['pos']}', 'Кезектеги орду: ${q['pos']}');
    case 'load':
      return tw('$n тапсырыс берілген, әлі шықпаған', 'Заказов: $n, ещё не выехал', 'Orders: $n, not left yet', '$n buyurtma berilgan, hali chiqmagan', '$n буйрутма берилген, али чыга элек');
    case 'road':
      return tw('Жолда, $n тапсырыс', 'В пути, заказов: $n', 'On the way, orders: $n', 'Yo‘lda, $n buyurtma', 'Жолдо, $n буйрутма');
    case 'back':
      return tw('Қайтып келе жатыр', 'Возвращается', 'Coming back', 'Qaytib kelmoqda', 'Кайтып келатат');
    default:
      return tw('Сменада емес', 'Не на смене', 'Not on shift', 'Smenada emas', 'Сменада эмес');
  }
}

Future<bool> doAction(BuildContext context, String a, int id) async {
  try {
    await Api.i.post(a, {'id': id});
    return true;
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errText(e))));
    return true;
  }
}

class OrderCard extends StatefulWidget {
  final Map<String, dynamic> order;
  final String sort;
  final bool full;
  final Future<void> Function() onChanged;

  /// Курьердің өз тапсырысы: курьер жолы керек емес, оның орнына алатын сома мен клиент нөмірі
  final bool mine;
  /// Курьердің «Тапсырдым» батырмасы
  final VoidCallback? onDone;
  const OrderCard({super.key, required this.order, required this.sort, required this.onChanged, this.full = false, this.mine = false, this.onDone});

  @override
  State<OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<OrderCard> {
  bool _more = false;
  bool _busy = false;

  Map<String, dynamic> get o => widget.order;

  Future<void> _run(Future<bool> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    final changed = await f();
    if (changed) await widget.onChanged();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final st = (o['status'] as num).toInt();
    final type = (o['type'] as num).toInt();
    final clr = hexColor(o['status_color']);
    final items = List<Map<String, dynamic>>.from(o['items'] as List? ?? []);
    final fold = items.length >= 3 && !widget.full && !_more;
    final shown = fold ? items.take(2).toList() : items;
    final closed = [5, 6, 10].contains(st);
    final isCar = type == 1 && !closed;
    final mapOn = isCar && widget.sort != 'history';

    final give = o['can_give'] == true || o['can_table'] == true;
    final done = widget.onDone;
    // Кішкентай iPhone-да батырма статус пен уақытты қыспай, өз жолына түседі
    final narrow = MediaQuery.sizeOf(context).width < 380;
    final act = !give && done == null
        ? null
        : FilledButton.icon(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14)),
              onPressed: _busy ? null : (done ?? () => _run(() => doAction(context, o['can_table'] == true ? 'table' : 'give', (o['id'] as num).toInt()))),
              icon: Ico(o['can_table'] == true ? Far.utensils : Far.check, size: 16),
              label: Text(done != null ? tw('Тапсырдым', 'Доставил', 'Delivered', 'Topshirdim', 'Тапшырдым') : (o['can_table'] == true ? tw('Столда', 'На столе', 'On the table', 'Stolda', 'Столдо') : tw('Берілді', 'Выдан', 'Served', 'Berildi', 'Берилди'))),
            );
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Нөмірі, статусы, уақыты, тарихы, оң жақта «Берілді» / «Столда» / «Тапсырдым»
          Row(children: [
            NumBox('${o['number']}', clr),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (st != 11 && '${o['status_name']}'.isNotEmpty) Tag('${o['status_name']}', clr),
                Row(children: [
                  Flexible(fit: give || done != null ? FlexFit.loose : FlexFit.tight, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${o['time']}', style: const TextStyle(fontSize: 26, height: 1.25, fontWeight: FontWeight.w600)))),
                  const SizedBox(width: 8),
                  if (!widget.full)
                    IconBtn(Far.history, tw('Статус тарихы', 'История статусов', 'Status history', 'Status tarixi', 'Статус тарыхы'), () => showHistory(context, (o['id'] as num).toInt(), '${o['number']}'),
                        size: 40, bg: const Color(0xFFF3F7FB), line: const Color(0xFFE1EAF2), color: kMuted),
                ]),
              ]),
            ),
            if (act != null && !narrow) ...[const SizedBox(width: 8), act],
          ]),
          if (act != null && narrow) ...[const SizedBox(height: 12), act],
          if ('${o['preorder']}'.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [const Ico(Far.bell, size: 14, color: kRed), const SizedBox(width: 6), Text('${o['preorder']}', style: const TextStyle(color: kRed, fontWeight: FontWeight.w600))]),
            ),

          // Курьер
          if (isCar && !widget.mine) ...[
            const SizedBox(height: 12),
            _CourierRow(
              name: '${o['courier_name']}',
              can: o['courier_can_change'] == true,
              busy: _busy,
              onTap: () => _run(() => pickCourier(context, o)),
            ),
          ],

          // Тағамдар
          const _Div(),
          _row(tw('АТАУЫ', 'НАЗВАНИЕ', 'ITEM', 'NOMI', 'АТАЛЫШЫ'), tw('САНЫ', 'КОЛ-ВО', 'QTY', 'SONI', 'САНЫ'), tw('БАҒАСЫ', 'ЦЕНА', 'PRICE', 'NARXI', 'БААСЫ'), head: true),
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const Dash(),
            _row('${i + 1}. ${shown[i]['name']}', '${qtyFmt(shown[i]['qty'])} ${tw('дана', 'шт', 'pcs', 'dona', 'даана')}', money(shown[i]['sum'] as num)),
          ],
          if (items.length >= 3 && !widget.full)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Material(
                color: kPill,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => setState(() => _more = !_more),
                  child: SizedBox(
                    height: 36,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(_more ? tw('Жасыру', 'Скрыть', 'Hide', 'Yashirish', 'Жашыруу') : '+${items.length - 2} ${tw('тағы', 'ещё', 'more', 'yana', 'дагы')}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 6),
                      Ico(_more ? Far.chevronUp : Far.chevronDown, size: 11, color: kMuted),
                    ]),
                  ),
                ),
              ),
            ),
          if (type == 1) _row(tw('Жеткізу', 'Доставка', 'Delivery', 'Yetkazish', 'Жеткирүү'), '', money(o['delivery'] as num), muted: true),
          if (widget.mine) _row(tw('Алдын ала төлем', 'Предоплата', 'Prepayment', 'Oldindan to‘lov', 'Алдын ала төлөм'), '', money(o['prepay'] as num), muted: true),
          const Padding(padding: EdgeInsets.only(top: 6, bottom: 2), child: Divider(height: 1, color: kLine)),
          _row(widget.mine ? tw('Төлеуге', 'К оплате', 'To pay', 'To‘lashga', 'Төлөөгө') : tw('Жалпы', 'Итого', 'Total', 'Jami', 'Жалпы'), '', money((widget.mine ? o['rest'] : o['total']) as num), bold: true),

          // Төлем
          if (!widget.mine && (type == 1 || type == 2))
            _box([
              _row(tw('Предоплата', 'Предоплата', 'Prepayment', 'Oldindan to‘lov', 'Алдын ала төлөм') + ('${o['prepay_method']}'.isNotEmpty ? ' (${o['prepay_method']})' : ''), '', money(o['prepay'] as num), muted: true),
              _row(type == 1 ? tw('Курьерге (нал)', 'Курьеру (нал)', 'To courier (cash)', 'Kuryerga (naqd)', 'Курьерге (накталай)') : tw('Алғанда төлейді', 'При получении', 'Pays on receipt', 'Olganda to‘laydi', 'Алганда төлөйт'), '', money(o['pay_cash'] as num)),
            ])
          else if (type == 4 && '${o['payment_method']}'.isNotEmpty)
            _box([_row(tw('Төлем', 'Оплата', 'Payment', 'To‘lov', 'Төлөм'), '', '${o['payment_method']}')]),

          // Бас тарту себебі
          if (closed && ('${o['refuse_reason']}'.isNotEmpty || (o['kept_sum'] as num) > 0)) ...[
            const _Div(),
            _info(tw('Себебі', 'Причина', 'Reason', 'Sababi', 'Себеби'), '${o['refuse_reason']}'.isEmpty ? '—' : '${o['refuse_reason']}'),
            if ((o['kept_sum'] as num) > 0) _info(tw('Бізде қалды', 'Осталось у нас', 'We kept', 'Bizda qoldi', 'Бизде калды'), money(o['kept_sum'] as num)),
          ],

          // Мекенжай
          if ('${o['address']}'.isNotEmpty) ...[
            const _Div(),
            if (!widget.mine) _info(tw('Оператор', 'Оператор', 'Operator', 'Operator', 'Оператор'), '${o['operator']}'),
            _info(tw('Адрес', 'Адрес', 'Address', 'Manzil', 'Дарек'), '${o['address']}'),
            if ('${o['floor_apt']}'.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Ico(Far.building, size: 15),
                    const SizedBox(width: 8),
                    Flexible(child: Text('${o['floor_apt']}'.replaceAll(', ', ' · '), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                  ]),
                ),
              ),
            if (mapOn) ...[
              const SizedBox(height: 10),
              _MapBtn(() => openUrl('https://2gis.kz/${Uri.encodeComponent(Api.i.city)}/search/${Uri.encodeComponent('${o['address']}')}')),
            ],
          ],

          if (widget.mine && '${o['phone']}'.isNotEmpty) ...[
            const _Div(),
            _info(tw('Нөмір', 'Телефон', 'Phone', 'Raqam', 'Номер'), phoneFmt('${o['phone']}')),
            const SizedBox(height: 8),
            CallRow('${o['phone']}'),
          ],

          if (!widget.full) ...[
            const _Div(),
            OutlinedButton(
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailScreen(id: (o['id'] as num).toInt())));
                await widget.onChanged();
              },
              child: Text(tw('Толығырақ', 'Подробнее', 'Details', 'Batafsil', 'Толугураак')),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _box(List<Widget> l) => Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(10)),
        child: Column(children: l),
      );

  Widget _row(String a, String b, String c, {bool bold = false, bool muted = false, bool head = false}) {
    final s = head
        ? const TextStyle(fontSize: 10.5, letterSpacing: .4, fontWeight: FontWeight.w600, color: kMuted)
        : TextStyle(fontSize: bold ? 15 : 14, fontWeight: FontWeight.w600, color: muted ? kMuted : kInk);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(child: Text(a, style: s)),
        if (b.isNotEmpty) SizedBox(width: 60, child: Text(b, style: head ? s : const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: kMuted), textAlign: TextAlign.center)),
        const SizedBox(width: 8),
        ConstrainedBox(constraints: BoxConstraints(minWidth: b.isEmpty ? 0 : 80), child: Text(c, style: bold ? s.copyWith(fontSize: 18) : s, textAlign: TextAlign.right)),
      ]),
    );
  }

  Widget _info(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('$k:', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: kMuted)),
          const SizedBox(width: 8),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
        ]),
      );
}

/// Тапсырыс нөмірі: статус түсіндегі төртбұрыш
class NumBox extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  const NumBox(this.text, this.color, {super.key, this.size = 64});
  @override
  Widget build(BuildContext context) => Container(
        height: size,
        constraints: BoxConstraints(minWidth: size, maxWidth: size * 1.6),
        padding: EdgeInsets.symmetric(horizontal: size / 8),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * .22)),
        child: Center(widthFactor: 1, child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: TextStyle(fontSize: size * .375, fontWeight: FontWeight.w600, color: Colors.white)))),
      );
}

/// Үзік сызық
class Dash extends StatelessWidget {
  const Dash({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(height: 1, width: double.infinity, child: CustomPaint(painter: _DashPaint()));
}

class _DashPaint extends CustomPainter {
  const _DashPaint();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0xFFDDE0DB);
    for (double x = 0; x < s.width; x += 5) {
      c.drawRect(Rect.fromLTWH(x, 0, 3, 1), p);
    }
  }

  @override
  bool shouldRepaint(_DashPaint old) => false;
}

class _MapBtn extends StatelessWidget {
  final VoidCallback onTap;
  const _MapBtn(this.onTap);
  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFEEF6FB),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFCFE3F0))),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 50,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Ico(Far.mapMarkedAlt, size: 18, color: kBlue),
              const SizedBox(width: 12),
              Text(tw('Картадан ашу', 'Открыть на карте', 'Open on the map', 'Xaritada ochish', 'Картадан ачуу'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: kBlue)),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFCFE3F0))),
                child: const Text('2GIS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: kBlue)),
              ),
            ]),
          ),
        ),
      );
}

/// Қоңырау | WhatsApp
class CallRow extends StatelessWidget {
  final String phone;
  const CallRow(this.phone, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kBlue, padding: const EdgeInsets.symmetric(horizontal: 12)),
            onPressed: () => openUrl('tel:8$phone'),
            icon: const Ico(Far.phoneAlt, size: 15),
            label: FittedBox(fit: BoxFit.scaleDown, child: Text(tw('Қоңырау', 'Позвонить', 'Call', 'Qo‘ng‘iroq', 'Чалуу'))),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366), padding: const EdgeInsets.symmetric(horizontal: 12)), onPressed: () => openUrl('https://wa.me/7$phone'), child: const Text('WhatsApp'))),
      ]);
}

/// Терезе ішіндегі таңдау жолы (вебтегі .bp_li)
class SheetRow extends StatelessWidget {
  final IconData? icon;
  final Widget? lead;
  final String text;
  final String sub;
  final bool on;
  final bool check;
  final bool red;
  final VoidCallback? onTap;
  const SheetRow({super.key, this.icon, this.lead, required this.text, this.sub = '', this.on = false, this.check = false, this.red = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = red ? kRed : (on ? kGreenH : kInk);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Material(
        color: on ? kGreenBg : kPill,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                lead ??
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(color: red ? kRedBg : Colors.white, borderRadius: BorderRadius.circular(11)),
                      child: Center(child: Ico(icon!, size: 17, color: c)),
                    ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(text, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c)),
                    if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 13, color: kMuted)),
                  ]),
                ),
                if (check) const Ico(Far.check, size: 16, color: kGreen),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _CourierRow extends StatelessWidget {
  final String name;
  final bool can;
  final bool busy;
  final VoidCallback onTap;
  const _CourierRow({required this.name, required this.can, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(color: const Color(0xFFF2F7FB), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFDBE6EE))),
      child: Row(children: [
        const Ico(Far.motorcycle, color: kBlue),
        const SizedBox(width: 12),
        Text(tw('Курьер', 'Курьер', 'Courier', 'Kuryer', 'Курьер'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: kBlue)),
        const SizedBox(width: 14),
        Expanded(
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFDBE6EE))),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: can && !busy ? onTap : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  height: 54,
                  child: Row(children: [
                    Expanded(child: Text(name.isNotEmpty ? name : tw('Таңдау', 'Выбрать', 'Choose', 'Tanlash', 'Тандоо'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
                    busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Ico(can ? Far.chevronDown : Far.lock, size: 15, color: can ? kBlue : const Color(0xFFA3ABB5)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Div extends StatelessWidget {
  const _Div();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Divider(height: 1, color: kLine),
      );
}

/// Кішкентай белгі: статус, түрі
class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Tag(this.text, this.color, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: color == kText2 ? kPill : color.withValues(alpha: .13), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) Padding(padding: const EdgeInsets.only(right: 6), child: Ico(icon!, size: 11, color: color)),
            Flexible(child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12))),
          ]),
        );
}

/// Бос тізім, вебтегідей ақ карта
class EmptyBox extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyBox(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 44),
          child: Column(children: [
            Ico(icon, size: 40, color: const Color(0xFFC3C8CF)),
            const SizedBox(height: 14),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

class RetryBox extends StatelessWidget {
  final Object err;
  final VoidCallback onRetry;
  const RetryBox(this.err, this.onRetry, {super.key});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(errText(err), textAlign: TextAlign.center)),
        FilledButton(onPressed: onRetry, child: Text(tw('Қайталау', 'Повторить', 'Retry', 'Qaytarish', 'Кайталоо'))),
      ]);
}

/// Астынан шығатын терезе: тақырыбы мен өрістері, пернетақта ашылса көтеріледі
class SheetBox extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SheetBox({super.key, required this.title, required this.children});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              ...children,
            ]),
          ),
        ),
      );
}
