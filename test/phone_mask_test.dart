import 'package:berik_dst/t.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _v(String s, int at) => TextEditingValue(text: s, selection: TextSelection.collapsed(offset: at));

/// Пернетақта сияқты: `<` — өшіру, қалғаны — жазу
TextEditingValue type(String keys, [TextEditingValue v = const TextEditingValue(selection: TextSelection.collapsed(offset: 0))]) {
  for (final k in keys.split('')) {
    final at = v.selection.extentOffset;
    final n = k == '<'
        ? (at == 0 ? v : _v(v.text.substring(0, at - 1) + v.text.substring(at), at - 1))
        : _v(v.text.substring(0, at) + k + v.text.substring(at), at + 1);
    v = PhoneMask().formatEditUpdate(v, n);
  }
  return v;
}

TextEditingValue paste(String s) => PhoneMask().formatEditUpdate(TextEditingValue.empty, _v(s, s.length));

void main() {
  const full = '8 (707) 123-45-67';

  test('жазу', () {
    expect(type('7071234567').text, full);
    expect(type('87071234567').text, full);
    expect(type('+77071234567').text, full);
    expect(type('77471234567').text, '8 (747) 123-45-67');
    expect(type('8').text, '8 (');
    expect(type('707').text, '8 (707');
  });

  test('артық сан нөмірді бұзбайды', () {
    expect(type('70712345679').text, full);
    expect(type('77712345679').text, '8 (777) 123-45-67');
  });

  test('соңынан бәрі өшеді, әр басқанда бір сан', () {
    var v = type('7071234567');
    for (var n = 9; n >= 0; n--) {
      v = type('<', v);
      expect(phone10(v.text).length, n, reason: v.text);
    }
    expect(v.text, '');
    expect(type('8<').text, '');
  });

  test('ескі «8 (707) » күйінен де өшеді', () => expect(type('<', _v('8 (707) ', 8)).text, '8 (70'));

  test('ортасынан түзету: курсор орнында қалады', () {
    var v = type('<', _v(full, 10));
    expect(v.text, '8 (707) 134-56-7');
    v = type('2', v);
    expect((v.text, v.selection.extentOffset), (full, 10));
    // Жақшадан кейін тұрып өшірсе, алдындағы сан өшеді
    v = type('<', _v(full, 8));
    expect((v.text, v.selection.extentOffset), ('8 (701) 234-56-7', 5));
    expect(type('7', v).text, full);
  });

  test('көшіріп қою', () {
    for (final s in ['+7 707 123 45 67', '87071234567', '7071234567', '8 (707) 123-45-67']) {
      expect(paste(s).text, full);
    }
  });

  test('толық емес нөмір 10 сан болып саналмайды', () {
    expect(phone10('8 (707) 123-45-6').length, 9);
    expect(phone10(full), '7071234567');
  });
}
