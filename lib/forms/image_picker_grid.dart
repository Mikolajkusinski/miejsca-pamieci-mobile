import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:path/path.dart' as p;

/// 3-slot grid of 96 px thumbnails with an add tile and per-image remove.
class ImagePickerGrid extends StatelessWidget {
  static const maxImages = 3;

  /// Backend limits: larger files and other formats are refused there.
  static const maxImageBytes = 5 * 1024 * 1024;
  static const _formats = {'.jpg', '.jpeg', '.png', '.webp', '.gif'};

  final List<File> images;
  final VoidCallback onChanged;

  const ImagePickerGrid(
      {super.key, required this.images, required this.onChanged});

  Future<void> _pick() async {
    final free = maxImages - images.length;
    final picked = await ImagePicker().pickMultiImage(
        // The plugin refuses a limit below two; the loop enforces the rest.
        limit: free < 2 ? null : free,
        // Resizing also turns iPhone HEIC photos into JPEG.
        maxWidth: 2560,
        maxHeight: 2560,
        imageQuality: 85);
    var tooLarge = false, wrongFormat = false;
    for (final image in picked) {
      if (images.length >= maxImages) break;
      final file = File(image.path);
      if (!_formats.contains(p.extension(image.path).toLowerCase())) {
        wrongFormat = true;
        continue;
      }
      if (await file.length() > maxImageBytes) {
        tooLarge = true;
        continue;
      }
      images.add(file);
    }
    if (tooLarge) showErrorToast(LocaleKeys.image_too_large.tr());
    if (wrongFormat) showErrorToast(LocaleKeys.image_wrong_format.tr());
    if (picked.isNotEmpty) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (var i = 0; i < images.length; i++)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  images[i],
                  width: 96,
                  height: 96,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: InkWell(
                  onTap: () {
                    images.removeAt(i);
                    onChanged();
                  },
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    child:
                        const Icon(Icons.close, size: 16, color: AppColors.cream),
                  ),
                ),
              ),
            ],
          ),
        if (images.length < maxImages)
          InkWell(
            onTap: _pick,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Icon(Icons.add_a_photo_outlined,
                  color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}
