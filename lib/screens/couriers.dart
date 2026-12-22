import 'package:flutter/material.dart';

import '../api.dart';
import '../t.dart';
import '../widgets/order_card.dart';
import '../widgets/ui.dart';
import 'orders.dart';
import '../widgets/fa.dart';

/// Курьерлер: тізім, қосу, өзгерту, өшіру (сайттағы /users/ беті)
class CouriersScreen extends StatefulWidget {
  const CouriersScreen({super.key});

  @override
  State<CouriersScreen> createState() => _CouriersScreenState();
}

class _CouriersScreenState extends State<CouriersScreen> {
  List<Map<String, dynamic>>? _list;
  Object? _err;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await Couriers.load(force: true);
      if (mounted) setState(() => _list = l);
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _edit([Map<String, dynamic>? c]) async {
    final n = TextEditingController(text: c == null ? '' : '${c['name']}');
    final p = TextEditingController(text: c == null ? '' : phoneFmt('${c['phone']}'));
    final ok = await showSheet<bool>(
      context,
      (ctx) => SheetBox(title: c == null ? tw('Курьер қосу', 'Добавить курьера', 'Add courier', 'Kuryer qo‘shish', 'Курьер кошуу') : tw('Курьерді өзгерту', 'Изменить курьера', 'Edit courier', 'Kuryerni o‘zgartirish', 'Курьерди өзгөртүү'), children: [
        TextField(controller: n, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: tw('Аты', 'Имя', 'Name', 'Ismi', 'Аты'))),
        const SizedBox(height: 12),
        TextField(
          controller: p,
          keyboardType: TextInputType.phone,
          inputFormatters: [PhoneMask()],
          decoration: InputDecoration(labelText: tw('Нөмір', 'Номер', 'Number', 'Raqam', 'Номер'), hintText: '8 (700) 000-00-00'),
        ),
        if (c == null) ...[
          const SizedBox(height: 10),
          Text(tw('Жаңа курьердің құпиясөзі: 123456', 'Пароль нового курьера: 123456', 'New courier password: 123456', 'Yangi kuryer paroli: 123456', 'Жаңы курьердин сырсөзү: 123456'), style: const TextStyle(fontSize: 13, color: kMuted)),
        ],
        const SizedBox(height: 18),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(tw('Сақтау', 'Сохранить', 'Save', 'Saqlash', 'Сактоо'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
    if (ok != true) return;
    try {
      if (c == null) {
        await Api.i.post('courier_add', {'name': n.text.trim(), 'phone': phone10(p.text)});
      } else {
        await Api.i.post('courier_edit', {'id': c['id'], 'name': n.text.trim(), 'phone': phone10(p.text)});
      }
      await _load();
    } catch (e) {
      _snack(errText(e));
    }
  }

  Future<void> _del(Map<String, dynamic> c) async {
    final ok = await askSheet(context, title: tw('Курьерді тізімнен өшіру керек пе?', 'Удалить курьера из списка?', 'Remove the courier from the list?', 'Kuryer ro‘yxatdan o‘chirilsinmi?', 'Курьерди тизмеден өчүрөсүзбү?'), text: '${c['name']}', ok: tw('Өшіру', 'Удалить', 'Remove', 'O‘chirish', 'Өчүрүү'), no: tw('Жоқ', 'Нет', 'No', 'Yo‘q', 'Жок'), danger: true);
    if (ok != true) return;
    try {
      await Api.i.post('courier_del', {'staff_id': c['staff_id']});
      await _load();
    } catch (e) {
      _snack(errText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = (_list ?? [])
        .where((c) => _q.isEmpty || '${c['name']} ${c['phone']}'.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text('${tw('Курьерлер', 'Курьеры', 'Couriers', 'Kuryerlar', 'Курьерлер')}${_list == null ? '' : ' · ${_list!.length}'}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Ico(Far.plus),
        label: Text(tw('Қосу', 'Добавить', 'Add', 'Qo‘shish', 'Кошуу')),
      ),
      body: _list == null
          ? Center(child: _err == null ? const CircularProgressIndicator() : Text(errText(_err!)))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
                TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(prefixIcon: const Ico(Far.search, size: 17, color: kMuted), hintText: tw('Іздеу', 'Поиск', 'Search', 'Qidirish', 'Издөө')),
                ),
                const SizedBox(height: 12),
                for (final c in list) ...[
                  Card(
                    child: ListTile(
                      onTap: () => _edit(c),
                      leading: CircleAvatar(
                        backgroundImage: '${c['img']}'.isEmpty ? null : NetworkImage(Api.i.img('${c['img']}')),
                        child: '${c['img']}'.isEmpty ? Text('${c['name']}'.trim().isEmpty ? '?' : '${c['name']}'.trim()[0].toUpperCase()) : null,
                      ),
                      title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text([phoneFmt('${c['phone']}'), if (c['q'] != null) queueText(c['q'] as Map)].join('\n')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: const Ico(Far.phoneAlt), onPressed: () => openUrl('tel:8${c['phone']}')),
                        IconButton(icon: const Ico(Far.trashAlt, color: Colors.red), onPressed: () => _del(c)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ]),
            ),
    );
  }
}
