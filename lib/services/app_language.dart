import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

const _channel = MethodChannel('memo_places/language');

/// Tells the system which language the app runs in, because the map takes the
/// names of towns and countries from there. Returns whether the map needs an
/// app restart to notice.
Future<bool> syncNativeLanguage(String languageCode) async {
  try {
    return await _channel.invokeMethod<bool>('set', languageCode) ?? false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}

Future<void> changeAppLanguage(BuildContext context, Locale locale) async {
  await context.setLocale(locale);
  if (await syncNativeLanguage(locale.languageCode)) {
    showInfoToast(LocaleKeys.map_language_restart.tr());
  }
}
