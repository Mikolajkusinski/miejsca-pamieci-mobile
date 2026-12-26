import 'package:flutter/material.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';

/// Smallest comfortable touch target.
const double minTarget = 40;

const _font = 'Manrope';
const _pill = StadiumBorder();

ThemeData _build(Brightness b) {
  final dark = b == Brightness.dark;
  final terra = dark ? TerraColors.dark : TerraColors.light;
  final scheme = ColorScheme(
    brightness: b,
    // #C8553D is too dim on dark surfaces, so dark mode leads with a lighter one.
    primary: dark ? AppColors.terracottaLight : AppColors.terracotta,
    onPrimary: dark ? AppColors.night : AppColors.white,
    primaryContainer: dark ? AppColors.terracotta : AppColors.terracottaPale,
    onPrimaryContainer: dark ? AppColors.white : AppColors.ink,
    secondary: AppColors.sand,
    onSecondary: dark ? AppColors.night : AppColors.ink,
    tertiary: AppColors.sage,
    onTertiary: dark ? AppColors.night : AppColors.ink,
    error: dark ? const Color(0xFFEF8E8E) : const Color(0xFF9B2C3F),
    onError: dark ? AppColors.night : AppColors.white,
    errorContainer: dark ? const Color(0xFF74202F) : const Color(0xFFF4B0B0),
    onErrorContainer: dark ? AppColors.white : AppColors.ink,
    surface: dark ? AppColors.nightPaper : AppColors.paper,
    onSurface: dark ? AppColors.cream : AppColors.ink,
    surfaceContainerHighest: dark ? AppColors.grey800 : AppColors.grey100,
    surfaceTint: Colors.transparent,
    onSurfaceVariant: dark ? AppColors.greyOnNight : AppColors.grey600,
    outline: dark ? AppColors.grey600 : AppColors.grey500,
    outlineVariant: dark ? AppColors.grey800 : AppColors.grey200,
    shadow: AppColors.ink,
    inverseSurface: dark ? AppColors.grey800 : AppColors.ink,
    onInverseSurface: AppColors.cream,
    inversePrimary: AppColors.sand,
  );
  final background = dark ? AppColors.night : AppColors.cream;

  final text = ThemeData(brightness: b, fontFamily: _font).textTheme.apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  TextStyle bold(TextStyle? style, double size) =>
      style!.copyWith(fontSize: size, fontWeight: FontWeight.w700);
  final textTheme = text.copyWith(
    headlineSmall: bold(text.headlineSmall, 26),
    titleLarge: bold(text.titleLarge, 20),
    titleMedium: bold(text.titleMedium, 17),
    titleSmall: text.titleSmall!.copyWith(fontWeight: FontWeight.w600),
    labelLarge: text.labelLarge!.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: text.labelMedium!.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
  );

  _FieldBorder inputBorder(Color color, [double width = 1]) =>
      _FieldBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    textTheme: textTheme,
    typography: Typography.material2021(
      // Material's letter spacing is made for Roboto.
      englishLike: Typography.englishLike2021.apply(letterSpacingFactor: 0),
    ),
    fontFamily: _font,
    extensions: [terra],
    dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      titleTextStyle: textTheme.titleLarge,
      titleSpacing: 4,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size.fromHeight(48),
        textStyle: textTheme.labelLarge!.copyWith(fontSize: 16),
        shape: _pill,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.primary,
        minimumSize: const Size(minTarget, 44),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.5)),
        textStyle: textTheme.labelLarge,
        shape: _pill,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        minimumSize: const Size(minTarget, 44),
        textStyle: textTheme.labelLarge,
        shape: _pill,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: scheme.onSurface,
        minimumSize: const Size.square(minTarget),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: inputBorder(scheme.outlineVariant),
      enabledBorder: inputBorder(scheme.outlineVariant),
      focusedBorder: inputBorder(scheme.primary, 1.5),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    listTileTheme: ListTileThemeData(iconColor: scheme.onSurfaceVariant),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      showDragHandle: true,
      dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.55),
      dragHandleSize: const Size(36, 4),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      labelTextStyle: WidgetStatePropertyAll(textTheme.bodyLarge),
    ),
    dialogTheme: DialogThemeData(
      titleTextStyle: textTheme.titleLarge,
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
  );
}

final lightTheme = _build(Brightness.light);
final darkTheme = _build(Brightness.dark);

/// A frame around the whole field, with the label inside instead of on the
/// line.
class _FieldBorder extends OutlineInputBorder {
  const _FieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _FieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => _FieldBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
  );

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) => super.paint(canvas, rect, textDirection: textDirection);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is _FieldBorder
      ? _FieldBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        )
      : super.lerpTo(b, t);
}
