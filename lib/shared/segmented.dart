import 'package:flutter/material.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';

typedef Segment<T> = ({T value, Widget child, String label});

/// Pill-shaped choice of one value: tinted track, rounded segments.
class Segmented<T> extends StatelessWidget {
  final List<Segment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  const Segmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final terra = TerraColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: ShapeDecoration(
        color: scheme.onSurface.withValues(alpha: 0.06),
        shape: const StadiumBorder(),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final segment in segments)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: segment.value == selected,
                  label: segment.label,
                  excludeSemantics: true,
                  onTap: () => onChanged(segment.value),
                  child: Material(
                    color: segment.value == selected
                        ? TerraColors.primaryTint(scheme)
                        : Colors.transparent,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => onChanged(segment.value),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: minTarget),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        child: IconTheme.merge(
                          data: IconThemeData(
                            color: segment.value == selected
                                ? terra.onPrimaryTint
                                : scheme.onSurface,
                          ),
                          child: DefaultTextStyle.merge(
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelMedium!
                                .copyWith(
                                  color: segment.value == selected
                                      ? terra.onPrimaryTint
                                      : scheme.onSurface,
                                ),
                            child: segment.child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
