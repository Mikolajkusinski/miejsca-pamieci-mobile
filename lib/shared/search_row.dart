import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Inside of a search pill: icon, field, clear and filters.
class SearchRow extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final int activeFilters;
  final VoidCallback onFilters;

  const SearchRow({
    super.key,
    required this.controller,
    required this.hint,
    required this.activeFilters,
    required this.onFilters,
    this.focusNode,
  });

  static final _compact = IconButton.styleFrom(
    fixedSize: const Size.square(minTarget),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodyLarge!;
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 5),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(Icons.search, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                style: style,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: style.copyWith(color: scheme.onSurfaceVariant),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  isDense: true,
                ),
              ),
            ),
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => controller.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      style: _compact,
                      tooltip: LocaleKeys.clear.tr(),
                      onPressed: controller.clear,
                      icon: const Icon(Icons.close),
                    ),
            ),
            IconButton(
              style: _compact,
              tooltip: LocaleKeys.filters.tr(),
              onPressed: onFilters,
              icon: Badge(
                isLabelVisible: activeFilters > 0,
                backgroundColor: scheme.tertiary,
                textColor: scheme.onTertiary,
                label: Text('$activeFilters'),
                child: const Icon(Icons.filter_list),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
