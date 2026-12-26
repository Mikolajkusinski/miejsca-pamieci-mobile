import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

/// Kilometres with one decimal, or two below one kilometre: 14,2 / 0,95.
String formatKm(BuildContext context, double km) => NumberFormat(
  km < 1 ? '0.00' : '0.0',
  Localizations.localeOf(context).languageCode,
).format(km);

/// "26 paź 2026", or an empty string when the API sent no date.
String formatDate(BuildContext context, String isoDate) {
  final date = DateTime.tryParse(isoDate);
  if (date == null) return '';
  return DateFormat.yMMMd(
    Localizations.localeOf(context).languageCode,
  ).format(date);
}

/// Hours, minutes and seconds: 01:14:20.
String formatDuration(Duration time) => [
  time.inHours,
  time.inMinutes % 60,
  time.inSeconds % 60,
].map((part) => part.toString().padLeft(2, '0')).join(':');
