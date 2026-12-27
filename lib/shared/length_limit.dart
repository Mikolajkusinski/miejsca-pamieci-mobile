import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Keeps a text within [max] units of its `length`, which is how the server
/// counts. `maxLength` alone counts an emoji as one. What doesn't fit is taken
/// from the text being entered, never from the end of the old one.
class LengthLimit extends TextInputFormatter {
  final int max;

  const LengthLimit(this.max);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.length <= max || text.length < oldValue.text.length) {
      return newValue;
    }
    // Some keyboards can't be interrupted in the middle of a word.
    if (newValue.isComposingRangeValid &&
        LengthLimitingTextInputFormatter.getDefaultMaxLengthEnforcement() !=
            MaxLengthEnforcement.enforced) {
      return newValue;
    }
    final cursor = newValue.selection.isValid
        ? newValue.selection.end
        : text.length;
    final after = text.substring(cursor);
    final room = max - after.length;
    if (room < 0) return oldValue;
    var end = 0;
    for (final character in text.substring(0, cursor).characters) {
      if (end + character.length > room) break;
      end += character.length;
    }
    return TextEditingValue(
      text: text.substring(0, end) + after,
      selection: TextSelection.collapsed(offset: end),
    );
  }
}

/// Counter under a field with a [LengthLimit], counting the same way.
InputCounterWidgetBuilder lengthCounter(TextEditingController controller) =>
    (
      context, {
      required currentLength,
      required isFocused,
      required maxLength,
    }) => Text(
      '${controller.text.length} / $maxLength',
      style: Theme.of(context).textTheme.bodySmall,
    );
