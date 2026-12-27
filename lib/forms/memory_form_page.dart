import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/remote_image.dart';
import 'package:memo_places_mobile/forms/place_form_fields.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// The screen around [PlaceFormFields]: what the moderator wrote, the save
/// button, validation and errors. Closes with what [onSave] returned.
class MemoryFormPage extends StatefulWidget {
  final String title;
  final PlaceFormData data;
  final Future<FormCatalogs> Function() loadCatalogs;
  final String positionTitle;
  final Widget position;
  final bool showSortof;
  final bool showLinks;

  /// Null for a new entry.
  final Moderation? moderation;

  /// Saves [data]. An [ApiException] keeps the form open and is shown; the
  /// next try must not repeat what already succeeded.
  final Future<Object?> Function() onSave;

  /// Whether the fields differ from the loaded entry; null when they don't
  /// have to.
  final bool Function()? fieldsChanged;

  const MemoryFormPage({
    super.key,
    required this.title,
    required this.data,
    required this.loadCatalogs,
    required this.positionTitle,
    required this.position,
    required this.onSave,
    this.fieldsChanged,
    this.showSortof = true,
    this.showLinks = true,
    this.moderation,
  });

  @override
  State<MemoryFormPage> createState() => _MemoryFormPageState();
}

class _MemoryFormPageState extends State<MemoryFormPage> {
  final _formKey = GlobalKey<FormState>();

  /// The fields appear once the categories are loaded.
  final _fieldsKey = GlobalKey();

  Future<void> _save() async {
    final form = _formKey.currentState!;
    final invalid = form.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(
        invalid.first.context,
        alignment: 0.2,
        duration: const Duration(milliseconds: 250),
      );
      return;
    }
    final data = widget.data;
    // Categories still loading: there is nothing to validate yet.
    if (data.typeId == null || data.periodId == null) return;
    FocusScope.of(context).unfocus();
    // The server ignores a save without changes, so the entry would stay
    // rejected.
    final fieldsChanged = widget.fieldsChanged?.call() ?? true;
    if ((widget.moderation?.isRejected ?? false) &&
        !fieldsChanged &&
        !data.photosChanged &&
        !data.changeSent) {
      showInfoToast(LocaleKeys.rejected_fix_hint.tr());
      return;
    }
    try {
      final result = await runWithBusyOverlay(context, widget.onSave);
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (error) {
      showErrorToast(error.message);
      // Photos sent before the failure are no longer waiting.
      if (mounted) setState(() {});
    }
  }

  Widget? _notice(BuildContext context) {
    final moderation = widget.moderation;
    switch (moderation?.status) {
      case ModerationStatus.verified:
        return NoticeBox.info(context, LocaleKeys.verified_edit_info.tr());
      case ModerationStatus.rejected:
        final comment = moderation!.rejectionComment;
        final textTheme = Theme.of(context).textTheme;
        return NoticeBox(
          icon: Icons.warning_amber,
          color: TerraColors.of(context).warning,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                LocaleKeys.rejected_title.tr(),
                style: textTheme.titleSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(moderation.reasonLabel),
              if (comment != null && comment.isNotEmpty)
                Text(
                  LocaleKeys.rejected_comment.tr(
                    namedArgs: {'comment': comment},
                  ),
                ),
              Text(
                LocaleKeys.rejected_fix_hint.tr(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      case ModerationStatus.pending || null:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final notice = _notice(context);
    return AppPage.scroll(
      title: widget.title,
      action: FilledButton(
        onPressed: _save,
        child: Text(
          widget.moderation?.isRejected ?? false
              ? LocaleKeys.save_and_resubmit.tr()
              : LocaleKeys.save.tr(),
        ),
      ),
      children: [
        if (notice != null) ...[notice, const SizedBox(height: 16)],
        Form(
          key: _formKey,
          child: PlaceFormFields(
            key: _fieldsKey,
            data: widget.data,
            loadCatalogs: widget.loadCatalogs,
            positionTitle: widget.positionTitle,
            position: widget.position,
            showSortof: widget.showSortof,
            showLinks: widget.showLinks,
          ),
        ),
      ],
    );
  }
}

/// Loads an entry before its form can be filled in.
class FormLoader<T> extends StatefulWidget {
  final String title;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T entry) builder;

  const FormLoader({
    super.key,
    required this.title,
    required this.load,
    required this.builder,
  });

  @override
  State<FormLoader<T>> createState() => _FormLoaderState<T>();
}

class _FormLoaderState<T> extends State<FormLoader<T>> {
  late Future<T> _entry = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _entry,
    builder: (context, snapshot) {
      if (snapshot.data case final entry?) {
        return widget.builder(context, entry);
      }
      return AppPage(
        title: widget.title,
        body: snapshot.hasError
            ? LoadError(
                error: snapshot.error,
                onRetry: () => setState(() {
                  _entry = widget.load();
                }),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    },
  );
}

/// Sends photo changes one at a time. What succeeded is no longer waiting in
/// [data], so trying again continues where it stopped.
Future<void> sendPhotos(
  PlaceFormData data, {
  required Future<void> Function(int imageId) delete,
  required Future<RemoteImage> Function(File image) upload,
}) async {
  try {
    while (data.removedImages.isNotEmpty) {
      try {
        await delete(data.removedImages.first.id);
      } on ApiException catch (error) {
        // Already gone: an earlier try worked but its answer got lost.
        if (error.statusCode != 404) rethrow;
      }
      data.removedImages.removeAt(0);
      data.changeSent = true;
    }
    while (data.images.isNotEmpty) {
      final stored = await upload(data.images.first);
      data.images.removeAt(0);
      data.storedImages.add(stored);
      data.changeSent = true;
    }
  } on ApiException catch (error) {
    throw ApiException(
      error.isLimit
          ? '${LocaleKeys.images_upload_failed.tr()} ${error.message}'
          : LocaleKeys.images_upload_failed.tr(),
      error.statusCode,
      error.type,
    );
  }
}
