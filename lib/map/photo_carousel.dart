import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Photos of a place or trail, each shown whole over its own blurred copy.
class PhotoCarousel extends StatefulWidget {
  static const double height = 200;

  final List<String> images;

  const PhotoCarousel({super.key, required this.images});

  @override
  State<PhotoCarousel> createState() => _PhotoCarouselState();
}

class _PhotoCarouselState extends State<PhotoCarousel> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _step(int by) => _controller.animateToPage(
    (_index + by) % widget.images.length,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final many = widget.images.length > 1;
    return SizedBox(
      height: PhotoCarousel.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.images.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (_, index) => _Photo(url: widget.images[index]),
          ),
          if (many) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: PhotoButton(
                  icon: Icons.chevron_left,
                  label: LocaleKeys.previous_photo.tr(),
                  onPressed: () => _step(-1),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: PhotoButton(
                  icon: Icons.chevron_right,
                  label: LocaleKeys.next_photo.tr(),
                  onPressed: () => _step(1),
                ),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 10,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.surface.withValues(alpha: 0.9),
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.images.length}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  final String url;

  const _Photo({required this.url});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Transform.scale(
                scale: 1.15,
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Image.network(
            url,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => Icon(
              Icons.broken_image_outlined,
              size: 40,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Round button that stays readable on top of a photo.
class PhotoButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  const PhotoButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    style: IconButton.styleFrom(
      backgroundColor: Theme.of(
        context,
      ).colorScheme.surface.withValues(alpha: 0.9),
      fixedSize: const Size.square(minTarget),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon),
  );
}
