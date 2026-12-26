import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memo_places_mobile/shared/length_limit.dart';

TextEditingValue _at(String text, int cursor) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: cursor),
);

void main() {
  const limit = LengthLimit(5);

  test('counts units, and never splits an emoji', () {
    expect(limit.formatEditUpdate(_at('', 0), _at('😀😀a', 5)).text, '😀😀a');
    expect(limit.formatEditUpdate(_at('', 0), _at('😀😀😀', 6)).text, '😀😀');
  });

  test('cuts what is entered, not the end of the text', () {
    final value = limit.formatEditUpdate(_at('abcd', 1), _at('aXYZbcd', 4));
    expect(value.text, 'aXbcd');
    expect(value.selection.baseOffset, 2);
  });

  test('a text that is too long already can be shortened', () {
    expect(
      limit.formatEditUpdate(_at('abcdefgh', 8), _at('abcdefg', 7)).text,
      'abcdefg',
    );
  });
}
