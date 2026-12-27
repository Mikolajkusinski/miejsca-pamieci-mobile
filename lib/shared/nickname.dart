import 'package:easy_localization/easy_localization.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Backend limit.
const maxNickname = 150;

final _allowed = RegExp(r"^[\p{L}\p{M}\p{N}_ .'\-]+$", unicode: true);
final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Whether others can see [name] next to what the user adds. No "@", so that
/// nobody publishes their e-mail address by mistake. The server refuses a few
/// more: names of the people who run the site and ones that imitate another.
bool isNickname(String name) =>
    _allowed.hasMatch(name) && _letterOrDigit.hasMatch(name);

String? validateNickname(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return LocaleKeys.field_required.tr();
  return isNickname(name) ? null : LocaleKeys.nickname_rules.tr();
}
