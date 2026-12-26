import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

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

/// "teraz", "5 minut temu", "wczoraj", "2 tygodnie temu"; the date from 30 days
/// on. From 24 hours on it counts calendar days, so "yesterday" is always the
/// previous date, and the same date is always in hours.
String formatAgo(BuildContext context, DateTime moment, {DateTime? now}) {
  final then = moment.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final ago = current.difference(then);
  final minutes = (ago.inSeconds / 60).round();
  // The server's clock can be ahead of the phone's.
  if (minutes < 1) return LocaleKeys.time_now.tr();
  if (minutes < 60) return LocaleKeys.time_minutes.plural(minutes);
  final hours = (minutes / 60).round();
  final days = DateTime.utc(current.year, current.month, current.day)
      .difference(DateTime.utc(then.year, then.month, then.day))
      .inDays;
  if (hours < 24 || days == 0) {
    return LocaleKeys.time_hours.plural(math.min(hours, 23));
  }
  if (days <= 1) return LocaleKeys.time_yesterday.tr();
  if (days < 7) return LocaleKeys.time_days.plural(days);
  if (days < 30) return LocaleKeys.time_weeks.plural(days ~/ 7);
  return formatDate(context, then.toIso8601String());
}

bool isWithinDay(DateTime moment) =>
    DateTime.now().difference(moment) < const Duration(days: 1);

/// Hours, minutes and seconds: 01:14:20.
String formatDuration(Duration time) => [
  time.inHours,
  time.inMinutes % 60,
  time.inSeconds % 60,
].map((part) => part.toString().padLeft(2, '0')).join(':');
