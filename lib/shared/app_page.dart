import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

const pagePadding = EdgeInsets.fromLTRB(20, 8, 20, 24);

/// A screen beside the map: title, content and, when there is one, the main
/// action fixed at the bottom.
class AppPage extends StatelessWidget {
  final String title;
  final Widget body;
  final Widget? action;

  const AppPage({
    super.key,
    required this.title,
    required this.body,
    this.action,
  });

  /// Content that scrolls as a whole. Form fields need this: a lazy list would
  /// drop the ones off screen and skip their validation.
  AppPage.scroll({
    super.key,
    required this.title,
    required List<Widget> children,
    this.action,
  }) : body = SingleChildScrollView(
         padding: pagePadding,
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.stretch,
           children: children,
         ),
       );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final action = this.action;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: body),
            if (action != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  border: Border(top: BorderSide(color: scheme.outlineVariant)),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: action,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String errorMessage(Object? error) => switch (error) {
  ApiException(:final message) => message,
  _ => LocaleKeys.alert_error.tr(),
};

/// Why loading failed, with a way to try again.
class LoadError extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;

  const LoadError({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(errorMessage(error), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(onPressed: onRetry, child: Text(LocaleKeys.refresh.tr())),
        ],
      ),
    ),
  );
}

/// Paper card with a hairline border.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(14, 10, 4, 10),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Icon button at the end of an [AppCard].
class CardAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const CardAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    style: IconButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
      minimumSize: const Size(minTarget, 48),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon),
  );
}

/// Tinted box with something the user should know.
class NoticeBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Widget child;

  const NoticeBox({
    super.key,
    required this.icon,
    required this.color,
    required this.child,
  });

  NoticeBox.info(BuildContext context, String text, {super.key})
    : icon = Icons.info_outline,
      color = TerraColors.of(context).me,
      child = Text(text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Color.lerp(Theme.of(context).colorScheme.surface, color, 0.14),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: color.withValues(alpha: 0.45)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 10),
        Expanded(child: child),
      ],
    ),
  );
}

/// Small outlined label with the state of an entry.
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: ShapeDecoration(
      color: color.withValues(alpha: 0.14),
      shape: StadiumBorder(side: BorderSide(color: color)),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelMedium!.copyWith(fontSize: 12),
    ),
  );
}

/// Asks before something that can't be undone. Returns true when confirmed.
Future<bool> confirmRemoval(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String? name,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (name != null)
              Text(name, style: Theme.of(dialogContext).textTheme.titleSmall),
            Text(message),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: scheme.onSurface),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 48),
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
