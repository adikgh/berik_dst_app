import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../look.dart';
import '../t.dart';
import '../widgets/fa.dart';
import '../widgets/live/card.dart';
import '../widgets/live/data.dart';
import '../widgets/ui.dart';

/// «Жеке деректер», вебтегі Аккаунт терезесі (acp): Профиль, Аватар, Фон, Пароль (user 2026-12-23).
/// Сақталса a=me ішіндегі user-дің өзгерген өрістерін қайтарады
class AvatarSheet extends StatefulWidget {
  final Ava ava;
  final Map<String, dynamic> user;
  const AvatarSheet({super.key, required this.ava, required this.user});

  @override
  State<AvatarSheet> createState() => _AvatarSheetState();
}

class _AvatarSheetState extends State<AvatarSheet> {
  late final Ava _a = {...widget.ava};
  final _ctl = LiveCtl();
  late int _grp = math.max(0, avaGroups.indexWhere((g) => g.contains(_a['id'])));
  int _tab = 0;
  bool _busy = false;
  String? _err;
  Uint8List? _photo, _cover;

  /// Бас киім мен көңіл күйі суреттері: «кейіпкер|бас киім» → суреттер
  final _pics = <String, (List<Uint8List>, List<Uint8List>)>{};

  String get _id => '${_a['id']}';
  String get _hat => '${_a['hat']}';
  bool get _icon => _id.isNotEmpty;
  /// Ескі сервер аты мен тегін бөлек жібермейді, онда «Профиль» шықпайды
  late final bool _named = widget.user['first'] is String;
  late final _first = TextEditingController(text: '${widget.user['first'] ?? ''}'), _last = TextEditingController(text: '${widget.user['last'] ?? ''}');
  final _pass = TextEditingController();
  bool _hide = true;
  static const _min = 4;

  String get _key => _named ? const ['me', 'ava', 'bg', 'pass'][_tab] : const ['ava', 'bg', 'pass'][_tab];

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _pass.dispose();
    super.dispose();
  }

  /// Осы бөлімде сақтайтын нәрсе бар ма
  bool get _dirty => switch (_key) {
        'me' => _first.text.trim() != '${widget.user['first']}'.trim() || _last.text.trim() != '${widget.user['last']}'.trim(),
        'pass' => _pass.text.trim().isNotEmpty,
        _ => _changed,
      };

  bool get _changed => const ['kind', 'id', 'hat', 'mood', 'bg', 'img', 'bgimg'].any((k) => _a[k] != widget.ava[k]);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tiles());
  }

  void _pick(Map<String, dynamic> m) {
    HapticFeedback.selectionClick();
    setState(() {
      _a.addAll(m);
      _err = null;
    });
    _tiles();
  }

  Future<void> _tiles() async {
    final id = _id, hat = _hat, k = '$id|$hat';
    if (!_icon || _pics[k] != null || avaHats(id).isEmpty && avaMoods(id, hat).isEmpty) return;
    // Карточка алдымен жаңа кейіпкерге ауыссын
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted || id != _id || hat != _hat) return;
    final r = await _ctl.tiles(id, hat);
    if (r != null && mounted) setState(() => _pics[k] = r);
  }

  void _setIcon(String id) => _pick({'kind': avaKind(id), 'id': id, 'hat': 'none', 'mood': 'idle', 'img': ''});

  void _setHat(String h) => _pick({'hat': h, 'mood': avaMoods(_id, h).contains(_a['mood']) ? _a['mood'] : 'idle'});

  /// Галереядан фото. HEIC те, үлкен фото да кішірейтілген JPG болып келеді
  Future<void> _own(bool cover) async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: cover ? 1600 : 1000, maxHeight: cover ? 1600 : 1000, imageQuality: 88);
      if (f == null || !mounted) return;
      final b = await f.readAsBytes();
      final uri = 'data:image/jpeg;base64,${base64Encode(b)}';
      if (!mounted) return;
      if (cover) {
        _cover = b;
        _pick({'bg': 'own', 'bgimg': uri});
      } else {
        _photo = b;
        _pick({'kind': 'photo', 'id': '', 'hat': 'none', 'mood': 'idle', 'img': uri});
      }
    } catch (_) {
      if (mounted) setState(() => _err = _word('type'));
    }
  }

  static String _word(String c) => switch (c) {
        'size' => tw('Фото 8 МБ-тан аспауы керек', 'Фото должно быть не больше 8 МБ', 'The photo must be under 8 MB', 'Rasm 8 MB dan oshmasin', 'Сүрөт 8 МБдан ашпасын'),
        'type' || 'file' => tw('Бұл фото ашылмады, басқасын таңдаңыз', 'Фото не открылось, выберите другое', 'This photo could not be opened, pick another', 'Rasm ochilmadi, boshqasini tanlang', 'Сүрөт ачылган жок, башкасын тандаңыз'),
        _ => tw('Сақталмады, қайта көріңіз', 'Не сохранилось, попробуйте ещё раз', 'Not saved, please try again', 'Saqlanmadi, qayta urinib ko‘ring', 'Сакталган жок, кайра аракет кылыңыз'),
      };

  Future<void> _save() async {
    final key = _key, p = _pass.text.trim();
    if (key == 'me' && _first.text.trim().isEmpty) return setState(() => _err = tw('Атыңызды жазыңыз', 'Напишите имя', 'Enter your name', 'Ismingizni yozing', 'Атыңызды жазыңыз'));
    if (key == 'pass' && p.length < _min) return setState(() => _err = tw('Кемінде $_min таңба керек', 'Нужно не менее $_min символов', 'At least $_min characters', 'Kamida $_min ta belgi kerak', 'Кеминде $_min белги керек'));
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      if (key == 'pass') {
        final bar = ScaffoldMessenger.of(context);
        await Api.i.changePassword(p);
        if (!mounted) return;
        Navigator.pop(context);
        bar.showSnackBar(SnackBar(content: Text(tw('Құпиясөз ауысты', 'Пароль изменён', 'Password changed', 'Parol o‘zgartirildi', 'Сырсөз алмашты'))));
        return;
      }
      if (key == 'me') {
        final f = _first.text.trim(), l = _last.text.trim();
        final d = await Api.i.post('name', {'name': f, 'surname': l});
        if (mounted) Navigator.pop(context, {'name': d['name'], 'first': f, 'last': l});
        return;
      }
      final kind = '${_a['kind']}';
      // Тізімдерде иконканың қозғалмайтын суреті тұрады
      final img = _icon ? await _ctl.still() : (kind == 'photo' ? _photo : null);
      if (_icon && img == null) throw ApiError('save');
      final d = await Api.i.upload('avatar', {
        for (final k in const ['kind', 'id', 'hat', 'mood', 'bg']) k: '${_a[k]}'
      }, {
        if (img != null) 'img': img,
        if (_a['bg'] == 'own' && _cover != null) 'bgimg': _cover!,
      });
      if (mounted) Navigator.pop(context, {'ava': d['ava'], 'img': (d['ava'] as Map)['img']});
    } catch (e) {
      if (!mounted) return;
      final c = e is ApiError ? e.code : '';
      setState(() {
        _busy = false;
        _err = c == 'network' || key == 'pass' ? errText(e) : _word(c);
      });
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: math.max(420, MediaQuery.sizeOf(context).height * .9 - MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(children: [
            GestureDetector(onTap: _ctl.poke, child: ClipRect(child: LiveCard(ava: {..._a}, name: '${widget.user['name']}', height: 236, ctl: _ctl, child: _head()))),
            Positioned(
              left: 0,
              right: 0,
              top: 10,
              child: IgnorePointer(child: Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: _a['bg'] == '' ? kFaint : const Color(0xB3FFFFFF), borderRadius: BorderRadius.circular(5))))),
            ),
            Positioned(
              right: 14,
              top: 14,
              child: Semantics(
                button: true,
                label: tw('Жабу', 'Закрыть', 'Close', 'Yopish', 'Жабуу'),
                child: Material(
                  color: const Color(0x59000000),
                  shape: const CircleBorder(),
                  child: InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(context), child: const SizedBox(width: 44, height: 44, child: Center(child: Ico(Far.times, size: 17, color: Colors.white)))),
                ),
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SubMenu(
              [
                if (_named) (tw('Профиль', 'Профиль', 'Profile', 'Profil', 'Профиль'), 0),
                (tw('Аватар', 'Аватар', 'Avatar', 'Avatar', 'Аватар'), 0),
                (tw('Фон', 'Фон', 'Cover', 'Fon', 'Фон'), 0),
                (tw('Пароль', 'Пароль', 'Password', 'Parol', 'Сырсөз'), 0),
              ],
              _tab,
              (i) {
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() {
                  _tab = i;
                  _err = null;
                });
              },
              gray: true,
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: ListView(
                key: ValueKey(_tab),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                children: switch (_key) { 'me' => _profile(), 'ava' => _avatars(), 'bg' => _covers(), _ => _password() },
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: !_dirty && _err == null
                ? SizedBox(width: double.infinity, height: MediaQuery.paddingOf(context).bottom)
                : Padding(
                    padding: EdgeInsets.fromLTRB(16, 10, 16, 14 + MediaQuery.paddingOf(context).bottom),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_err!, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: kRed))),
                      FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                        onPressed: _busy || !_dirty ? null : _save,
                        child: _busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                            : Text(tw('Сақтау', 'Сохранить', 'Save', 'Saqlash', 'Сактоо'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ),
          ),
        ]),
      );

  /// Аты, лауазымы, нөмірі. Жазылып жатқан аты бірден көрінеді
  Widget _head() {
    final n = _named ? '${_first.text.trim()} ${_last.text.trim()}'.trim() : '${widget.user['name']}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(n, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w600)),
      const SizedBox(height: 2),
      Text('${widget.user['position']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: kGreenH)),
      Text(phoneFmt('${widget.user['phone']}'), style: TextStyle(fontSize: 14, color: kText2)),
    ]);
  }

  Widget _label(String s) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(s, style: TextStyle(fontSize: 13, color: kText2)));

  void _typed(String _) => setState(() => _err = null);

  List<Widget> _profile() => [
        _label(tw('Аты', 'Имя', 'First name', 'Ism', 'Аты')),
        TextField(controller: _first, onChanged: _typed, maxLength: 50, textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.next, decoration: const InputDecoration(counterText: '')),
        const SizedBox(height: 14),
        _label(tw('Тегі', 'Фамилия', 'Last name', 'Familiya', 'Фамилиясы')),
        TextField(controller: _last, onChanged: _typed, maxLength: 50, textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.done, decoration: const InputDecoration(counterText: '')),
        const SizedBox(height: 14),
        _label(tw('Телефон (кіру логині)', 'Телефон (логин для входа)', 'Phone (your login)', 'Telefon (kirish logini)', 'Телефон (кирүү логини)')),
        Container(
          height: 56,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: kPill, borderRadius: BorderRadius.circular(12), border: Border.all(color: kLine)),
          child: Text(phoneFmt('${widget.user['phone']}'), style: TextStyle(fontSize: 16, color: kMuted)),
        ),
      ];

  List<Widget> _password() => [
        _label(tw('Жаңа пароль', 'Новый пароль', 'New password', 'Yangi parol', 'Жаңы сырсөз')),
        TextField(
          controller: _pass,
          obscureText: _hide,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onChanged: _typed,
          onSubmitted: (_) => _busy || !_dirty ? null : _save(),
          decoration: InputDecoration(
            helperText: tw('Келесі жолы осымен кіресіз', 'В следующий раз входите с ним', 'Use it the next time you log in', 'Keyingi safar shu bilan kirasiz', 'Кийинки жолу ушуну менен киресиз'),
            suffixIcon: IconButton(
              tooltip: _hide ? tw('Көрсету', 'Показать', 'Show', 'Ko‘rsatish', 'Көрсөтүү') : tw('Жасыру', 'Скрыть', 'Hide', 'Yashirish', 'Жашыруу'),
              icon: Ico(_hide ? Far.eye : Far.eyeSlash),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
        ),
      ];

  List<Widget> _avatars() {
    final names = [
      tw('Жануарлар', 'Животные', 'Animals', 'Hayvonlar', 'Жаныбарлар'),
      tw('Көліктер', 'Транспорт', 'Vehicles', 'Transport', 'Унаалар'),
      tw('Тағам', 'Еда', 'Food', 'Taomlar', 'Тамак'),
      tw('Ғарыш', 'Космос', 'Space', 'Koinot', 'Космос'),
      tw('Елестер', 'Призраки', 'Ghosts', 'Arvohlar', 'Элестер'),
      tw('Кейіпкерлер', 'Герои', 'Heroes', 'Qahramonlar', 'Каармандар'),
    ];
    final hats = avaHats(_id), moods = _icon ? avaMoods(_id, _hat) : const <String>[], p = _pics['$_id|$_hat'];
    return [
      Row(children: [
        _wide(Far.camera, tw('Өз фотом', 'Своё фото', 'My photo', 'O‘z rasmim', 'Өз сүрөтүм'), _a['kind'] == 'photo', () => _own(false)),
        const SizedBox(width: 8),
        _wide(Far.times, tw('Аватарсыз', 'Без аватара', 'No avatar', 'Avatarsiz', 'Аватарсыз'), _a['kind'] == 'none', () => _pick({'kind': 'none', 'id': '', 'hat': 'none', 'mood': 'idle', 'img': ''})),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (i, s) in names.indexed)
          Semantics(
            button: true,
            selected: i == _grp,
            child: Material(
              color: i == _grp ? kGreen : kPill,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _grp = i),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Text(s, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: i == _grp ? Colors.white : kText2))),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      _grid([for (final k in avaGroups[_grp]) _tile(_id == k, () => _setIcon(k), CustomPaint(size: Size.infinite, painter: _Icon(avaAll.indexOf(k), _sheet)))]),
      if (hats.isNotEmpty) ...[
        _title(tw('Бас киімі', 'Головной убор', 'Headwear', 'Bosh kiyim', 'Баш кийими')),
        _grid([for (final (i, h) in hats.indexed) _tile(_hat == h, () => _setHat(h), _shot(p?.$1, i, 'h$_id$i'))]),
      ],
      if (moods.isNotEmpty) ...[
        _title(tw('Көңіл күйі', 'Настроение', 'Mood', 'Kayfiyat', 'Маанайы')),
        _grid([for (final (i, m) in moods.indexed) _tile(_a['mood'] == m, () => _pick({'mood': m}), _shot(p?.$2, i, 'm$_id$i'))]),
      ],
    ];
  }

  List<Widget> _covers() => [
        Row(children: [
          _wide(Far.camera, tw('Өз фотом', 'Своё фото', 'My photo', 'O‘z rasmim', 'Өз сүрөтүм'), _a['bg'] == 'own', () => _own(true)),
          const SizedBox(width: 8),
          _wide(Far.times, tw('Фонсыз', 'Без фона', 'No cover', 'Fonsiz', 'Фонсуз'), _a['bg'] == '', () => _pick({'bg': '', 'bgimg': ''})),
        ]),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.46,
          children: [
            for (final (i, k) in avaBgs.indexed)
              Semantics(
                button: true,
                selected: _a['bg'] == k,
                label: '${tw('Фон', 'Фон', 'Cover', 'Fon', 'Фон')} ${i + 1}',
                child: GestureDetector(
                  onTap: () => _pick({'bg': k, 'bgimg': ''}),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: EdgeInsets.all(_a['bg'] == k ? 3 : 0),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(width: _a['bg'] == k ? 2.5 : 0, color: _a['bg'] == k ? kGreen : Colors.transparent)),
                    child: ClipRRect(borderRadius: BorderRadius.circular(_a['bg'] == k ? 13 : 16), child: Image.asset('assets/ava/bg_$k.webp', fit: BoxFit.cover)),
                  ),
                ),
              ),
          ],
        ),
      ];

  Widget _title(String s) => Padding(padding: const EdgeInsets.fromLTRB(0, 18, 0, 10), child: Text(s, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)));

  Widget _grid(List<Widget> l) => GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 5, mainAxisSpacing: 8, crossAxisSpacing: 8, children: l);

  Widget _shot(List<Uint8List>? l, int i, String k) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: l == null || i >= l.length ? const SizedBox.expand() : Image.memory(l[i], key: ValueKey(k), gaplessPlayback: true, fit: BoxFit.contain),
      );

  Widget _tile(bool on, VoidCallback onTap, Widget w) => Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(color: on ? kGreenBg : kPill, borderRadius: BorderRadius.circular(16), border: Border.all(width: 2, color: on ? kGreen : Colors.transparent)),
            clipBehavior: Clip.antiAlias,
            child: w,
          ),
        ),
      );

  Widget _wide(IconData i, String s, bool on, VoidCallback onTap) => Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: kPill,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(width: 2, color: on ? kGreen : Colors.transparent)),
            child: InkWell(
              customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onTap: onTap,
              child: SizedBox(
                height: 48,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Ico(i, size: 16, color: kGreenT),
                  const SizedBox(width: 8),
                  Flexible(child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
          ),
        ),
      );
}

final _sheet = _Sheet().._load();

/// Барлық иконка бір суретте: icons.webp, 12 баған, әрқайсысы 168 px
class _Sheet extends ChangeNotifier {
  ImageInfo? img;
  void _load() => const AssetImage('assets/ava/icons.webp').resolve(ImageConfiguration.empty).addListener(ImageStreamListener((i, _) {
        img = i;
        notifyListeners();
      }, onError: (_, __) {}));
}

class _Icon extends CustomPainter {
  final int i;
  final _Sheet s;
  _Icon(this.i, this.s) : super(repaint: s);

  @override
  void paint(Canvas canvas, Size size) {
    final m = s.img?.image;
    if (m != null) canvas.drawImageRect(m, Rect.fromLTWH(i % 12 * 168, (i ~/ 12) * 168, 168, 168), Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_Icon o) => o.i != i;
}
