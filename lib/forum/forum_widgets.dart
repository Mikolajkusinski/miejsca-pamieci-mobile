import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/shared/app_logo.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Initials on a colour that stays the same for one person.
class UserAvatar extends StatelessWidget {
  final int? userId;
  final String? name;
  final double size;

  const UserAvatar({
    super.key,
    required this.userId,
    required this.name,
    this.size = 36,
  });

  /// First and last word: "Anna Maria Malinowska" gives "AM".
  static String initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    final letters = [
      words.first.characters.firstOrNull,
      if (words.length > 1) words.last.characters.firstOrNull,
    ].nonNulls;
    return letters.join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = this.name;
    final (background, foreground) = name == null
        ? (scheme.outline, scheme.surface)
        : [
            (scheme.primary, scheme.onPrimary),
            (scheme.tertiary, scheme.onTertiary),
            (TerraColors.of(context).me, scheme.surface),
            (scheme.onSurfaceVariant, scheme.surface),
          ][(userId ?? 0) % 4];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: name == null
            ? Icon(Icons.person, size: size * 0.6, color: foreground)
            : Text(
                initials(name),
                // Has to fit the circle.
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: foreground,
                  fontSize: size * 0.38,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}

String authorName(ForumEntry entry) =>
    entry.authorName ?? LocaleKeys.deleted_user.tr();

/// Photo of a place, or the logo when there is none.
class PlaceImage extends StatelessWidget {
  final String? url;
  final double? width;
  final double height;

  const PlaceImage({
    super.key,
    required this.url,
    required this.height,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return SizedBox(
      width: width,
      height: height,
      child: ExcludeSemantics(
        child: url == null
            ? const _NoPhoto()
            : Image.network(
                url,
                fit: BoxFit.cover,
                // A list of full-size photos would fill the memory.
                cacheWidth: 1080,
                errorBuilder: (_, _, _) => const _NoPhoto(),
              ),
      ),
    );
  }
}

class _NoPhoto extends StatelessWidget {
  const _NoPhoto();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: Color.lerp(scheme.surface, scheme.secondary, 0.26)!,
      child: Center(
        child: Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const AppLogo(height: 32),
        ),
      ),
    );
  }
}

/// Grey labels with the categories of a place.
class CategoryChips extends StatelessWidget {
  final List<String> labels;

  const CategoryChips(this.labels, {super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final label in labels)
          TintedLabel(
            label,
            background: scheme.onSurface.withValues(alpha: 0.08),
            color: scheme.onSurfaceVariant,
          ),
      ],
    );
  }
}

class TintedLabel extends StatelessWidget {
  final String text;
  final Color background;
  final Color color;

  const TintedLabel(
    this.text, {
    super.key,
    required this.background,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: ShapeDecoration(
      color: background,
      shape: const StadiumBorder(),
    ),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.labelMedium!.copyWith(fontSize: 12, color: color),
    ),
  );
}

/// Marks something from the last 24 hours.
class RecentDot extends StatelessWidget {
  const RecentDot({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    margin: const EdgeInsets.only(right: 6),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      shape: BoxShape.circle,
    ),
  );
}

/// How many entries there are, and their order.
class SortHeader<S extends Object> extends StatelessWidget {
  final String title;
  final S selected;
  final Map<S, String> options;
  final ValueChanged<S> onChanged;

  const SortHeader({
    super.key,
    required this.title,
    required this.selected,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: textTheme.titleMedium!.copyWith(fontSize: 15)),
          PopupMenuButton<S>(
            tooltip: LocaleKeys.sort_by.tr(),
            initialValue: selected,
            position: PopupMenuPosition.under,
            borderRadius: BorderRadius.circular(99),
            onSelected: (value) {
              if (value != selected) onChanged(value);
            },
            itemBuilder: (_) => [
              for (final MapEntry(:key, :value) in options.entries)
                PopupMenuItem(value: key, child: Text(value)),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      options[selected]!,
                      style: textTheme.labelLarge!.copyWith(color: primary),
                    ),
                  ),
                  Icon(Icons.keyboard_arrow_down, color: primary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Edit and delete, for the author of an entry.
class EntryMenu extends StatelessWidget {
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const EntryMenu({super.key, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback action, [
      Color? color,
    ]) => PopupMenuItem(
      value: action,
      child: Row(
        children: [
          Icon(icon, color: color ?? scheme.onSurface),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: color)),
        ],
      ),
    );
    return PopupMenuButton<VoidCallback>(
      tooltip: LocaleKeys.more_actions.tr(),
      icon: Icon(Icons.more_horiz, color: scheme.onSurfaceVariant),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(minTarget),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      position: PopupMenuPosition.under,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        item(Icons.edit, LocaleKeys.edit.tr(), onEdit),
        item(Icons.delete, LocaleKeys.delete.tr(), onDelete, scheme.error),
      ],
    );
  }
}

/// Small text button under an entry.
class EntryAction extends StatelessWidget {
  final IconData? icon;
  final String label;
  final Color? color;
  final VoidCallback? onPressed;

  const EntryAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: color,
        minimumSize: const Size(minTarget, minTarget),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: Theme.of(context).textTheme.labelMedium,
        iconSize: 19,
      ),
      onPressed: onPressed,
      icon: icon == null ? null : Icon(icon),
      label: Text(label),
    );
  }
}

/// Like button; [label] shows the word next to the number.
class LikeButton extends StatelessWidget {
  final ForumEntry entry;
  final bool label;
  final VoidCallback? onPressed;

  const LikeButton(
    this.entry, {
    super.key,
    required this.onPressed,
    this.label = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: entry.liked,
    label: label ? null : LocaleKeys.like.tr(),
    child: EntryAction(
      icon: entry.liked ? Icons.favorite : Icons.favorite_border,
      color: entry.liked ? Theme.of(context).colorScheme.primary : null,
      label: label
          ? '${LocaleKeys.like.tr()} · ${entry.likes}'
          : '${entry.likes}',
      onPressed: onPressed,
    ),
  );
}

/// Number with an icon, read out as [semantics].
class IconCount extends StatelessWidget {
  final IconData icon;
  final int count;
  final String semantics;
  final Color? color;

  const IconCount({
    super.key,
    required this.icon,
    required this.count,
    required this.semantics,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 5),
          Text(
            '$count',
            style: Theme.of(
              context,
            ).textTheme.bodySmall!.copyWith(fontSize: 13, color: color),
          ),
        ],
      ),
    );
  }
}

/// Entries on one paper card, separated by hairlines.
class SliverCardList extends StatelessWidget {
  final int count;
  final Widget Function(BuildContext context, int index, BorderRadius corners)
  itemBuilder;

  const SliverCardList({
    super.key,
    required this.count,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const radius = Radius.circular(14);
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.all(radius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      sliver: SliverList.separated(
        itemCount: count,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) => itemBuilder(
          context,
          index,
          BorderRadius.vertical(
            top: index == 0 ? radius : Radius.zero,
            bottom: index == count - 1 ? radius : Radius.zero,
          ),
        ),
      ),
    );
  }
}

TextStyle metaStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall!.copyWith(
      fontSize: 12.5,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

/// When something happened, with a dot when it was in the last 24 hours.
class AgoText extends StatelessWidget {
  final DateTime moment;

  /// Wraps the time in a longer text.
  final String Function(String time)? text;

  const AgoText(this.moment, {super.key, this.text});

  @override
  Widget build(BuildContext context) {
    final time = formatAgo(context, moment);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isWithinDay(moment)) const RecentDot(),
        Flexible(
          child: Text(
            text?.call(time) ?? time,
            textAlign: TextAlign.end,
            style: metaStyle(context),
          ),
        ),
      ],
    );
  }
}
