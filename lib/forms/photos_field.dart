import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memo_places_mobile/Objects/remote_image.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:path/path.dart' as p;

/// Photos of a place or trail: the ones on the server, the ones picked now and
/// a tile for more. Changes the lists in place; nothing is sent from here.
class PhotosField extends StatefulWidget {
  static const maxImages = 3;

  /// Backend limits: larger files and other formats are refused there.
  static const maxImageBytes = 5 * 1024 * 1024;
  static const _formats = {'.jpg', '.jpeg', '.png', '.webp', '.gif'};

  final List<RemoteImage> stored;
  final List<File> added;

  /// Called with a photo to delete from the server on save.
  final ValueChanged<RemoteImage> onRemoveStored;

  const PhotosField({
    super.key,
    this.stored = const [],
    required this.added,
    required this.onRemoveStored,
  });

  @override
  State<PhotosField> createState() => _PhotosFieldState();
}

class _PhotosFieldState extends State<PhotosField> {
  int get _free =>
      PhotosField.maxImages - widget.stored.length - widget.added.length;

  Future<void> _pick() async {
    final picked = await ImagePicker().pickMultiImage(
      // The plugin refuses a limit below two; the loop enforces the rest.
      limit: _free < 2 ? null : _free,
      // Resizing also turns iPhone HEIC photos into JPEG.
      maxWidth: 2560,
      maxHeight: 2560,
      imageQuality: 85,
    );
    var tooLarge = false, wrongFormat = false;
    for (final image in picked) {
      if (_free <= 0) break;
      final file = File(image.path);
      if (!PhotosField._formats.contains(
        p.extension(image.path).toLowerCase(),
      )) {
        wrongFormat = true;
      } else if (await file.length() > PhotosField.maxImageBytes) {
        tooLarge = true;
      } else {
        widget.added.add(file);
      }
    }
    if (tooLarge) showErrorToast(LocaleKeys.image_too_large.tr());
    if (wrongFormat) showErrorToast(LocaleKeys.image_wrong_format.tr());
    if (mounted) setState(() {});
  }

  Widget _photo(ImageProvider image, VoidCallback onRemove) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image(
            image: image,
            width: 96,
            height: 96,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 96,
              height: 96,
              color: scheme.surfaceContainerHighest,
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: LocaleKeys.remove_photo.tr(),
            style: IconButton.styleFrom(
              fixedSize: const Size.square(minTarget),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => setState(onRemove),
            icon: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.9),
                shape: BoxShape.circle,
              ),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.close, size: 18),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final image in widget.stored)
              _photo(
                NetworkImage(image.url),
                () => widget.onRemoveStored(image),
              ),
            for (final file in widget.added)
              _photo(FileImage(file), () => widget.added.remove(file)),
            if (_free > 0)
              Tooltip(
                message: LocaleKeys.add_photo.tr(),
                child: Material(
                  color: scheme.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: scheme.outline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _pick,
                    child: SizedBox.square(
                      dimension: 96,
                      child: Icon(
                        Icons.add_a_photo,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          LocaleKeys.photos_hint.tr(),
          style: Theme.of(
            context,
          ).textTheme.bodySmall!.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
