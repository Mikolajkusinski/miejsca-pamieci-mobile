import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:memo_places_mobile/shared/app_logo.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/shared/search_row.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Height of the one-row islands.
const double islandHeight = 50;

/// Gap between the islands and the edges of the screen.
const double islandInset = 16;

/// Distance of the main action from the bottom safe area.
const double actionBottom = 10;

/// Distance of [MapControls] from the bottom safe area: above the main action.
const double controlsBottom = 80;

/// Full-screen map with islands on top. The keyboard slides over it, so
/// nothing on the map moves.
class MapScaffold extends StatelessWidget {
  final List<Widget> children;

  const MapScaffold({super.key, required this.children});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(fit: StackFit.expand, children: children),
    ),
  );
}

/// The brand mark in the top left corner.
class BrandIsland extends StatelessWidget {
  const BrandIsland({super.key});

  @override
  Widget build(BuildContext context) => const Glass(
    child: SizedBox(
      width: 56,
      height: islandHeight,
      child: Center(child: AppLogo(height: 36)),
    ),
  );
}

/// Forum, menu and account in the top right corner.
class NavIsland extends StatelessWidget {
  /// First letter of the signed-in user's name; null for guests.
  final String? userInitial;
  final VoidCallback onForum;
  final VoidCallback onMenu;
  final VoidCallback onAccount;

  const NavIsland({
    super.key,
    required this.userInitial,
    required this.onForum,
    required this.onMenu,
    required this.onAccount,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = userInitial;
    return Glass(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            style: _compact,
            tooltip: LocaleKeys.forum.tr(),
            onPressed: onForum,
            icon: const Icon(Icons.forum_outlined),
          ),
          const SizedBox(width: 4),
          IconButton(
            style: _compact,
            tooltip: LocaleKeys.menu.tr(),
            onPressed: onMenu,
            icon: const Icon(Icons.menu),
          ),
          const SizedBox(width: 4),
          if (initial == null)
            Flexible(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(minTarget, minTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onAccount,
                child: Text(
                  LocaleKeys.sign_in.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
          else
            Semantics(
              button: true,
              label: LocaleKeys.profile.tr(),
              child: Material(
                color: scheme.tertiary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onAccount,
                  child: SizedBox.square(
                    dimension: minTarget,
                    child: Center(
                      child: Text(
                        initial.toUpperCase(),
                        style: Theme.of(context).textTheme.labelLarge!.copyWith(
                          color: scheme.onTertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Search field with the filters button at its end.
class SearchIsland extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final int activeFilters;
  final VoidCallback onFilters;

  const SearchIsland({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.activeFilters,
    required this.onFilters,
  });

  @override
  Widget build(BuildContext context) => Glass(
    child: SearchRow(
      controller: controller,
      focusNode: focusNode,
      hint: LocaleKeys.search.tr(),
      activeFilters: activeFilters,
      onFilters: onFilters,
    ),
  );
}

/// Zoom and "my location". Stands in one place whatever opens on the map.
class MapControls extends StatelessWidget {
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onLocate;

  const MapControls({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onLocate,
  });

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, VoidCallback onPressed) =>
        IconButton(
          style: IconButton.styleFrom(
            fixedSize: const Size.square(44),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          tooltip: label,
          onPressed: onPressed,
          icon: Icon(icon),
        );
    return Glass(
      padding: const EdgeInsets.all(4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.add, LocaleKeys.zoom_in.tr(), onZoomIn),
          button(Icons.remove, LocaleKeys.zoom_out.tr(), onZoomOut),
          Container(
            width: 28,
            height: 1,
            margin: const EdgeInsets.symmetric(vertical: 4),
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          button(Icons.my_location, LocaleKeys.my_location.tr(), onLocate),
        ],
      ),
    );
  }
}

/// The start view's main action.
class AddPill extends StatelessWidget {
  static const double height = 56;

  final VoidCallback onPressed;

  const AddPill({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        elevation: 6,
        shadowColor: scheme.shadow.withValues(alpha: 0.4),
        iconSize: 24,
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.add_location_alt),
      label: Text(LocaleKeys.add_to_map.tr(), maxLines: 1),
    );
  }
}

final _compact = IconButton.styleFrom(
  fixedSize: const Size.square(minTarget),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);
