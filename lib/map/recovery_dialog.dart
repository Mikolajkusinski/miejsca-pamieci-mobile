import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

enum Recovery { resume, finish, discard }

/// Asks what to do with an unfinished recording; null means "decide later".
Future<Recovery?> showRecoveryDialog(
  BuildContext context,
  TrailRecording recording,
) => showDialog<Recovery>(
  context: context,
  builder: (dialogContext) {
    final theme = Theme.of(dialogContext);

    Future<void> discard() async {
      final confirmed = await confirmRemoval(
        dialogContext,
        title: LocaleKeys.record_discard_title.tr(),
        message: LocaleKeys.record_discard_info.tr(),
        action: LocaleKeys.record_discard.tr(),
      );
      if (confirmed && dialogContext.mounted) {
        Navigator.pop(dialogContext, Recovery.discard);
      }
    }

    return AlertDialog(
      title: Text(LocaleKeys.recover_title.tr()),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              LocaleKeys.recover_info.tr(
                namedArgs: {
                  'distance': formatKm(dialogContext, recording.km),
                  'time': formatDuration(recording.elapsed),
                },
              ),
              style: theme.textTheme.bodyMedium!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, Recovery.resume),
              child: Text(LocaleKeys.recover_continue.tr()),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext, Recovery.finish),
              child: Text(
                LocaleKeys.recover_finish.tr(),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: discard,
              child: Text(LocaleKeys.recover_discard.tr()),
            ),
          ],
        ),
      ),
    );
  },
);
