import 'package:flutter/material.dart';

/// "Terra Studio" brand colours, the same as in the web app
/// (FrontendV2/src/app/theme.ts). Screens use the theme's [ColorScheme] and
/// [TerraColors], never these values directly.
abstract final class AppColors {
  static const terracotta = Color(0xFFC8553D);
  static const terracottaDark = Color(0xFFA8442E);
  static const terracottaLight = Color(0xFFE07A5F);
  static const terracottaPale = Color(0xFFEBA08B);
  static const sand = Color(0xFFF2CC8F);
  static const sage = Color(0xFF81B29A);
  static const sageDark = Color(0xFF5E937A);
  static const cream = Color(0xFFF4F1DE);
  static const paper = Color(0xFFFFFDF7);
  static const white = Color(0xFFFFFFFF);

  static const ink = Color(0xFF2D2A26);
  static const night = Color(0xFF1C1A17);
  static const nightPaper = Color(0xFF27241F);

  static const grey100 = Color(0xFFF1EDE0);
  static const grey200 = Color(0xFFE3DDC6);
  static const grey500 = Color(0xFF8A826D);
  static const grey600 = Color(0xFF6B6355);
  static const grey700 = Color(0xFF524B40);
  static const grey800 = Color(0xFF3A352E);
  static const greyOnNight = Color(0xFFC4BCA3);
}

/// Terra roles that [ColorScheme] has no place for.
@immutable
class TerraColors extends ThemeExtension<TerraColors> {
  final Color success;
  final Color onSuccess;
  final Color warning;
  final Color onWarning;

  /// The user's own position on the map.
  final Color me;

  /// Border of terracotta pins.
  final Color pinBorder;

  /// Places and trails still waiting for a moderator.
  final Color unverified;
  final Color unverifiedBorder;

  /// A route being recorded.
  final Color draft;

  /// Text on a light tint of the primary colour.
  final Color onPrimaryTint;

  /// Opacity of glass surfaces lying on the map.
  final double glassAlpha;

  const TerraColors({
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.onWarning,
    required this.me,
    required this.pinBorder,
    required this.unverified,
    required this.unverifiedBorder,
    required this.draft,
    required this.onPrimaryTint,
    required this.glassAlpha,
  });

  static const light = TerraColors(
    success: Color(0xFF3F7A5E),
    onSuccess: AppColors.white,
    warning: Color(0xFFD98A2B),
    onWarning: AppColors.ink,
    me: Color(0xFF3B5B7E),
    pinBorder: AppColors.terracottaDark,
    unverified: AppColors.grey500,
    unverifiedBorder: AppColors.grey700,
    draft: AppColors.sageDark,
    onPrimaryTint: AppColors.terracottaDark,
    glassAlpha: 0.75,
  );

  static const dark = TerraColors(
    success: AppColors.sage,
    onSuccess: AppColors.night,
    warning: Color(0xFFF0B65A),
    onWarning: AppColors.night,
    me: Color(0xFF8DB4DA),
    pinBorder: AppColors.terracotta,
    unverified: AppColors.grey500,
    unverifiedBorder: AppColors.grey700,
    draft: AppColors.sageDark,
    onPrimaryTint: AppColors.terracottaPale,
    glassAlpha: 0.70,
  );

  static TerraColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<TerraColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  /// Background of selected segments and list rows.
  static Color primaryTint(ColorScheme scheme) =>
      Color.lerp(scheme.surface, scheme.primary, 0.12)!;

  @override
  TerraColors copyWith() => this;

  @override
  TerraColors lerp(TerraColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}
