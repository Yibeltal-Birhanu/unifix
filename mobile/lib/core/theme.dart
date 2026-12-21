import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// App-wide theme mode preference (defaults to system).
final StateProvider<ThemeMode> themeModeProvider = StateProvider<ThemeMode>(
  (Ref ref) => ThemeMode.system,
);

/// Backward-compatible color constants mapped to light-mode tokens.
/// Prefer `context.ds.*` inside widgets so dark mode and theming apply cleanly.
abstract final class AppColors {
  static const Color primary = Color(0xFF0F766E);
  static const Color primaryHover = Color(0xFF115E59);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF6F7F9);
  static const Color sunken = Color(0xFFECEFF4);
  static const Color danger = Color(0xFFB91C1C);
  static const Color warning = Color(0xFFD97706);
  static const Color success = Color(0xFF16A34A);
  static const Color ink = Color(0xFF111827);
  static const Color muted = Color(0xFF475569);
  static const Color border = Color(0xFFE1E6EE);
}

/// 3-tier design tokens encoded as a typed Flutter [ThemeExtension].
///
/// Every screen and shared widget reads colors, spacing, radii, and motion
/// durations from `context.ds` so light/dark mode and density stay unified.
@immutable
class DsTokens extends ThemeExtension<DsTokens> {
  const DsTokens({
    required this.surfacePage,
    required this.surfaceCard,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.actionPrimary,
    required this.actionPrimaryHover,
    required this.onAction,
    required this.accentText,
    required this.accentSoft,
    required this.accentBorder,
    required this.borderDefault,
    required this.borderStrong,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.navBg,
    required this.navBorder,
    required this.heroStart,
    required this.heroEnd,
    required this.heroGlow,
    required this.space1,
    required this.space2,
    required this.space3,
    required this.space4,
    required this.space5,
    required this.space6,
    required this.space8,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.radiusXl,
    required this.radius2xl,
    required this.radiusFull,
    required this.durationFast,
    required this.durationBase,
    required this.durationModerate,
    required this.curveEnter,
    required this.curveStandard,
  });

  final Color surfacePage;
  final Color surfaceCard;
  final Color surfaceRaised;
  final Color surfaceSunken;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color actionPrimary;
  final Color actionPrimaryHover;
  final Color onAction;
  final Color accentText;
  final Color accentSoft;
  final Color accentBorder;
  final Color borderDefault;
  final Color borderStrong;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;
  final Color navBg;
  final Color navBorder;
  final Color heroStart;
  final Color heroEnd;
  final Color heroGlow;

  final double space1;
  final double space2;
  final double space3;
  final double space4;
  final double space5;
  final double space6;
  final double space8;

  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double radiusXl;
  final double radius2xl;
  final double radiusFull;

  final Duration durationFast;
  final Duration durationBase;
  final Duration durationModerate;
  final Curve curveEnter;
  final Curve curveStandard;

  static const DsTokens light = DsTokens(
    surfacePage: Color(0xFFF4F7FA),
    surfaceCard: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFECF2F7),
    surfaceSunken: Color(0xFFEDF2F6),
    textPrimary: Color(0xFF112B42),
    textSecondary: Color(0xFF486075),
    textTertiary: Color(0xFF586F81),
    actionPrimary: Color(0xFF0F766E),
    actionPrimaryHover: Color(0xFF115E59),
    onAction: Color(0xFFFFFFFF),
    accentText: Color(0xFF0F766E),
    accentSoft: Color(0xFFDCF6F0),
    accentBorder: Color(0xFFB9DDD8),
    borderDefault: Color(0xFFDDE6ED),
    borderStrong: Color(0xFF7A9491),
    success: Color(0xFF15803D),
    successSoft: Color(0xFFEAF7EE),
    warning: Color(0xFFB45309),
    warningSoft: Color(0xFFFFF6DF),
    danger: Color(0xFFB91C1C),
    dangerSoft: Color(0xFFFDECEC),
    info: Color(0xFF1D4ED8),
    infoSoft: Color(0xFFEAF1FF),
    navBg: Color(0xFFFFFFFF),
    navBorder: Color(0xFFDDE6ED),
    heroStart: Color(0xFF0F766E),
    heroEnd: Color(0xFF0B304E),
    heroGlow: Color(0x2E0F766E),
    space1: 4,
    space2: 8,
    space3: 12,
    space4: 16,
    space5: 20,
    space6: 24,
    space8: 32,
    radiusSm: 8,
    radiusMd: 14,
    radiusLg: 17,
    radiusXl: 22,
    radius2xl: 26,
    radiusFull: 999,
    durationFast: Duration(milliseconds: 120),
    durationBase: Duration(milliseconds: 200),
    durationModerate: Duration(milliseconds: 320),
    curveEnter: Cubic(0.0, 0.0, 0.2, 1.0),
    curveStandard: Cubic(0.4, 0.0, 0.2, 1.0),
  );

  static const DsTokens dark = DsTokens(
    surfacePage: Color(0xFF081623),
    surfaceCard: Color(0xFF102434),
    surfaceRaised: Color(0xFF193447),
    surfaceSunken: Color(0xFF0A1C2B),
    textPrimary: Color(0xFFF2F8F7),
    textSecondary: Color(0xFFB9CCCA),
    textTertiary: Color(0xFF8CA5A2),
    actionPrimary: Color(0xFF0E8177),
    actionPrimaryHover: Color(0xFF0F8A7E),
    onAction: Color(0xFFFFFFFF),
    accentText: Color(0xFF5EEAD4),
    accentSoft: Color(0xFF11302D),
    accentBorder: Color(0xFF1F5A55),
    borderDefault: Color(0xFF254051),
    borderStrong: Color(0xFF6F8A88),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF102B1C),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF2E220D),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF331518),
    info: Color(0xFF60A5FA),
    infoSoft: Color(0xFF13243E),
    navBg: Color(0xFF0E2030),
    navBorder: Color(0xFF254051),
    heroStart: Color(0xFF0F766E),
    heroEnd: Color(0xFF0B304E),
    heroGlow: Color(0x4D2DD4BF),
    space1: 4,
    space2: 8,
    space3: 12,
    space4: 16,
    space5: 20,
    space6: 24,
    space8: 32,
    radiusSm: 8,
    radiusMd: 14,
    radiusLg: 17,
    radiusXl: 22,
    radius2xl: 26,
    radiusFull: 999,
    durationFast: Duration(milliseconds: 120),
    durationBase: Duration(milliseconds: 200),
    durationModerate: Duration(milliseconds: 320),
    curveEnter: Cubic(0.0, 0.0, 0.2, 1.0),
    curveStandard: Cubic(0.4, 0.0, 0.2, 1.0),
  );

  @override
  DsTokens copyWith({
    Color? surfacePage,
    Color? surfaceCard,
    Color? surfaceRaised,
    Color? surfaceSunken,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? actionPrimary,
    Color? actionPrimaryHover,
    Color? onAction,
    Color? accentText,
    Color? accentSoft,
    Color? accentBorder,
    Color? borderDefault,
    Color? borderStrong,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    Color? infoSoft,
    Color? navBg,
    Color? navBorder,
    Color? heroStart,
    Color? heroEnd,
    Color? heroGlow,
  }) {
    return DsTokens(
      surfacePage: surfacePage ?? this.surfacePage,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      actionPrimary: actionPrimary ?? this.actionPrimary,
      actionPrimaryHover: actionPrimaryHover ?? this.actionPrimaryHover,
      onAction: onAction ?? this.onAction,
      accentText: accentText ?? this.accentText,
      accentSoft: accentSoft ?? this.accentSoft,
      accentBorder: accentBorder ?? this.accentBorder,
      borderDefault: borderDefault ?? this.borderDefault,
      borderStrong: borderStrong ?? this.borderStrong,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      navBg: navBg ?? this.navBg,
      navBorder: navBorder ?? this.navBorder,
      heroStart: heroStart ?? this.heroStart,
      heroEnd: heroEnd ?? this.heroEnd,
      heroGlow: heroGlow ?? this.heroGlow,
      space1: space1,
      space2: space2,
      space3: space3,
      space4: space4,
      space5: space5,
      space6: space6,
      space8: space8,
      radiusSm: radiusSm,
      radiusMd: radiusMd,
      radiusLg: radiusLg,
      radiusXl: radiusXl,
      radius2xl: radius2xl,
      radiusFull: radiusFull,
      durationFast: durationFast,
      durationBase: durationBase,
      durationModerate: durationModerate,
      curveEnter: curveEnter,
      curveStandard: curveStandard,
    );
  }

  @override
  DsTokens lerp(ThemeExtension<DsTokens>? other, double t) {
    if (other is! DsTokens) return this;
    return DsTokens(
      surfacePage: Color.lerp(surfacePage, other.surfacePage, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      actionPrimary: Color.lerp(actionPrimary, other.actionPrimary, t)!,
      actionPrimaryHover: Color.lerp(
        actionPrimaryHover,
        other.actionPrimaryHover,
        t,
      )!,
      onAction: Color.lerp(onAction, other.onAction, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentBorder: Color.lerp(accentBorder, other.accentBorder, t)!,
      borderDefault: Color.lerp(borderDefault, other.borderDefault, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
      navBorder: Color.lerp(navBorder, other.navBorder, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
      heroGlow: Color.lerp(heroGlow, other.heroGlow, t)!,
      space1: lerpDouble(space1, other.space1, t)!,
      space2: lerpDouble(space2, other.space2, t)!,
      space3: lerpDouble(space3, other.space3, t)!,
      space4: lerpDouble(space4, other.space4, t)!,
      space5: lerpDouble(space5, other.space5, t)!,
      space6: lerpDouble(space6, other.space6, t)!,
      space8: lerpDouble(space8, other.space8, t)!,
      radiusSm: lerpDouble(radiusSm, other.radiusSm, t)!,
      radiusMd: lerpDouble(radiusMd, other.radiusMd, t)!,
      radiusLg: lerpDouble(radiusLg, other.radiusLg, t)!,
      radiusXl: lerpDouble(radiusXl, other.radiusXl, t)!,
      radius2xl: lerpDouble(radius2xl, other.radius2xl, t)!,
      radiusFull: lerpDouble(radiusFull, other.radiusFull, t)!,
      durationFast: durationFast,
      durationBase: durationBase,
      durationModerate: durationModerate,
      curveEnter: curveEnter,
      curveStandard: curveStandard,
    );
  }
}

/// Shorthand for reading [DsTokens] from the nearest [Theme].
extension DsThemeContext on BuildContext {
  DsTokens get ds => Theme.of(this).extension<DsTokens>() ?? DsTokens.light;
}

ThemeData buildAppTheme() => _buildTheme(DsTokens.light, Brightness.light);

ThemeData buildDarkAppTheme() => _buildTheme(DsTokens.dark, Brightness.dark);

ThemeData _buildTheme(DsTokens tokens, Brightness brightness) {
  final ColorScheme scheme =
      ColorScheme.fromSeed(
        seedColor: tokens.actionPrimary,
        brightness: brightness,
      ).copyWith(
        primary: tokens.actionPrimary,
        onPrimary: tokens.onAction,
        secondary: tokens.accentText,
        surface: tokens.surfaceCard,
        onSurface: tokens.textPrimary,
        onSurfaceVariant: tokens.textSecondary,
        outline: tokens.borderDefault,
        outlineVariant: tokens.borderDefault,
        error: tokens.danger,
        onError: tokens.onAction,
      );

  final TextTheme textTheme = TextTheme(
    displaySmall: TextStyle(
      fontSize: 32,
      fontWeight: FontWeight.w800,
      height: 1.12,
      letterSpacing: -0.7,
      color: tokens.textPrimary,
    ),
    headlineSmall: TextStyle(
      fontSize: 25,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: -0.45,
      color: tokens.textPrimary,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      height: 1.25,
      letterSpacing: -0.25,
      color: tokens.textPrimary,
    ),
    titleMedium: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      height: 1.3,
      letterSpacing: -0.15,
      color: tokens.textPrimary,
    ),
    titleSmall: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: tokens.textPrimary,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.5, color: tokens.textPrimary),
    bodyMedium: TextStyle(fontSize: 15, height: 1.5, color: tokens.textPrimary),
    bodySmall: TextStyle(
      fontSize: 13.5,
      height: 1.45,
      color: tokens.textSecondary,
    ),
    labelLarge: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: tokens.textPrimary,
    ),
    labelMedium: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: tokens.textPrimary,
    ),
    labelSmall: TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.35,
      color: tokens.textSecondary,
    ),
  );

  final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(tokens.radiusLg),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: tokens.surfacePage,
    textTheme: textTheme,
    extensions: <ThemeExtension<dynamic>>[tokens],
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.surfacePage,
      foregroundColor: tokens.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
      titleTextStyle: TextStyle(
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.55,
        color: tokens.textPrimary,
      ),
    ),
    cardTheme: CardThemeData(
      color: tokens.surfaceCard,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: cardShape.copyWith(side: BorderSide(color: tokens.borderDefault)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.surfaceCard,
      hintStyle: TextStyle(color: tokens.textTertiary, fontSize: 15),
      labelStyle: TextStyle(color: tokens.textSecondary, fontSize: 15),
      prefixIconColor: tokens.textSecondary,
      suffixIconColor: tokens.textSecondary,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        borderSide: BorderSide(color: tokens.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        borderSide: BorderSide(color: tokens.borderDefault),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        borderSide: BorderSide(color: tokens.accentText, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        borderSide: BorderSide(color: tokens.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        borderSide: BorderSide(color: tokens.danger, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: tokens.actionPrimary,
        foregroundColor: tokens.onAction,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
        ),
        textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        backgroundColor: tokens.surfaceCard,
        side: BorderSide(color: tokens.borderDefault),
        foregroundColor: tokens.textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
        ),
        textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: tokens.accentText,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: tokens.textPrimary,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: tokens.surfaceCard,
      selectedColor: tokens.accentSoft,
      side: BorderSide(color: tokens.borderDefault),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
      ),
      labelStyle: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tokens.surfaceCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(tokens.radius2xl),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.surfaceCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusXl),
      ),
    ),
    dividerTheme: DividerThemeData(color: tokens.borderDefault, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.dark
          ? tokens.surfaceRaised
          : tokens.textPrimary,
      contentTextStyle: const TextStyle(fontSize: 14.5, color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
      ),
    ),
  );
}
