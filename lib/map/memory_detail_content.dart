import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/place.dart';
import 'package:memo_places_mobile/Objects/trail.dart';
import 'package:memo_places_mobile/map/photo_carousel.dart';
import 'package:memo_places_mobile/services/trail_math.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/shared/safe_url.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:url_launcher/url_launcher.dart';

/// Everything the detail surfaces render beyond the title, resolved from
/// the detail endpoints (the list DTOs carry only ids).
class MemoryDetail {
  final Category? period;
  final Category? type;
  final Category? sortof;
  final Moderation moderation;
  final String description;
  final String wikiLink;
  final String topicLink;
  final List<String> images;
  final String creationDate;

  /// A place has one point, a trail its whole route.
  final List<LatLng> points;
  final bool isTrail;
  final bool forumOpen;

  const MemoryDetail({
    required this.period,
    required this.type,
    required this.moderation,
    required this.description,
    required this.wikiLink,
    required this.topicLink,
    required this.images,
    required this.creationDate,
    required this.points,
    this.isTrail = false,
    this.forumOpen = false,
    this.sortof,
  });

  factory MemoryDetail.fromPlace(Place place) => MemoryDetail(
    period: place.periodCategory,
    type: place.typeCategory,
    moderation: place.moderation,
    sortof: place.sortofCategory,
    description: place.description,
    wikiLink: place.wikiLink,
    topicLink: place.topicLink,
    images: [for (final image in place.images) image.url],
    creationDate: place.creationDate,
    points: [LatLng(place.lat, place.lng)],
    forumOpen: place.forumOpen,
  );

  factory MemoryDetail.fromTrail(Trail trail) => MemoryDetail(
    period: trail.periodCategory,
    type: trail.typeCategory,
    moderation: trail.moderation,
    description: trail.description,
    wikiLink: trail.wikiLink,
    topicLink: trail.topicLink,
    images: [for (final image in trail.images) image.url],
    creationDate: trail.creationDate,
    points: trail.coordinates,
    isTrail: true,
  );

  /// From [position] to the place, or to the closest point of the trail.
  double? kmFrom(LatLng? position) {
    if (position == null || points.isEmpty) return null;
    return points
            .map((point) => metersBetween(position, point))
            .reduce(math.min) /
        1000;
  }
}

/// The details of a place or trail in the Memory Sheet.
class MemoryDetailContent extends StatelessWidget {
  final MemoryDetail detail;

  final String? title;
  final LatLng? userPosition;
  final VoidCallback? onForum;

  const MemoryDetailContent({
    super.key,
    required this.detail,
    this.title,
    this.userPosition,
    this.onForum,
  });

  Future<void> _openMaps() async {
    final focus = detail.points.first;
    final url = Uri.parse(
      'https://www.google.com/maps/search/?api=1'
      '&query=${focus.latitude},${focus.longitude}',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      showErrorToast(LocaleKeys.google_maps_error.tr());
    }
  }

  Future<void> _openLink(String link) async {
    // Server data is not trusted: only plain http(s) URLs may launch.
    final url = parseSafeHttpUrl(link);
    if (url != null && await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      showErrorToast(LocaleKeys.link_error.tr());
    }
  }

  Widget _chip(BuildContext context, String label, {bool warning = false}) {
    final scheme = Theme.of(context).colorScheme;
    final terra = TerraColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: ShapeDecoration(
        color: warning
            ? terra.warning
            : scheme.onSurface.withValues(alpha: 0.08),
        shape: const StadiumBorder(),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium!.copyWith(
          color: warning ? terra.onWarning : scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _link(String label, String url) => TextButton.icon(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    onPressed: () => _openLink(url),
    iconAlignment: IconAlignment.end,
    icon: const Icon(Icons.open_in_new, size: 16),
    label: Text(label),
  );

  Widget _rejection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final comment = detail.moderation.rejectionComment;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: scheme.onErrorContainer),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${detail.moderation.statusLabel}: '
              '${detail.moderation.reasonLabel}',
              style: textTheme.titleSmall!.copyWith(
                color: scheme.onErrorContainer,
              ),
            ),
            if (comment != null && comment.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(comment),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).languageCode;
    final date = formatDate(context, detail.creationDate);
    final km = detail.kmFrom(userPosition);
    final meta = [
      if (date.isNotEmpty) LocaleKeys.added_on.tr(namedArgs: {'date': date}),
      if (km != null)
        LocaleKeys.distance_away.tr(
          namedArgs: {'distance': formatKm(context, km)},
        ),
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail.images.isNotEmpty) PhotoCarousel(images: detail.images),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title case final title?)
                Padding(
                  // Clear of the sheet's close button.
                  padding: EdgeInsets.only(
                    right: detail.images.isEmpty ? 44 : 0,
                    bottom: 2,
                  ),
                  child: Text(title, style: textTheme.titleLarge),
                ),
              if (meta.isNotEmpty)
                Text(
                  meta,
                  style: textTheme.bodyMedium!.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 14),
              if (detail.moderation.isRejected) ...[
                _rejection(context),
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (detail.moderation.status == ModerationStatus.pending)
                    _chip(
                      context,
                      detail.isTrail
                          ? LocaleKeys.unverified_trail.tr()
                          : LocaleKeys.unverified_place.tr(),
                      warning: true,
                    ),
                  for (final category in [
                    detail.type,
                    detail.sortof,
                    detail.period,
                  ].nonNulls)
                    _chip(context, category.label(language)),
                ],
              ),
              if (detail.isTrail && detail.points.length > 1) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.straighten, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        LocaleKeys.trail_length.tr(
                          namedArgs: {
                            'distance': formatKm(
                              context,
                              lengthKm(detail.points),
                            ),
                          },
                        ),
                        style: textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ],
              if (detail.description.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(detail.description, style: textTheme.bodyMedium),
              ],
              if (detail.forumOpen && onForum != null) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: onForum,
                  icon: const Icon(Icons.forum_outlined),
                  label: Text(LocaleKeys.forum_talks.tr()),
                ),
              ],
              if (detail.points.isNotEmpty) ...[
                SizedBox(height: detail.forumOpen && onForum != null ? 8 : 16),
                OutlinedButton.icon(
                  onPressed: _openMaps,
                  icon: const Icon(Icons.directions),
                  label: Text(LocaleKeys.open_google_maps.tr()),
                ),
              ],
              if (detail.wikiLink.isNotEmpty || detail.topicLink.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      if (detail.wikiLink.isNotEmpty)
                        _link(LocaleKeys.wikipedia.tr(), detail.wikiLink),
                      if (detail.topicLink.isNotEmpty)
                        _link(LocaleKeys.related_link.tr(), detail.topicLink),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
