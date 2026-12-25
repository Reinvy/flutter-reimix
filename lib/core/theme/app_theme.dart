import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';
import '../constants/app_dimensions.dart';
import 'mood_theme.dart';

/// Custom Material 3 [ThemeExtension] for Reimix 2.0 glass surfaces,
/// borders, text hierarchy, shimmers, and mood accents.
class ReimixThemeColors extends ThemeExtension<ReimixThemeColors> {
  final Color glassFill;
  final Color glassBorder;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color shimmerBase;
  final Color shimmerHighlight;
  final Color cardShadow;
  final Color accent;
  final Color secondaryAccent;
  final Color divider;

  const ReimixThemeColors({
    required this.glassFill,
    required this.glassBorder,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.cardShadow,
    required this.accent,
    required this.secondaryAccent,
    required this.divider,
  });

  static ReimixThemeColors of(BuildContext context) {
    return Theme.of(context).extension<ReimixThemeColors>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? _build(Brightness.dark, MoodTheme.of(MoodType.calm))
            : _build(Brightness.light, MoodTheme.of(MoodType.calm)));
  }

  static ReimixThemeColors _build(Brightness brightness, MoodColors mood) {
    final isDark = brightness == Brightness.dark;
    if (isDark) {
      return ReimixThemeColors(
        glassFill: mood.surfaceTintDark.withValues(alpha: 0.68),
        glassBorder: Colors.white.withValues(alpha: 0.10),
        surfaceElevated: mood.surfaceTintDark,
        textPrimary: const Color(0xFFF7F2F5),
        textSecondary: const Color(0xFFB8AAB4),
        shimmerBase: Colors.white.withValues(alpha: 0.06),
        shimmerHighlight: Colors.white.withValues(alpha: 0.14),
        cardShadow: mood.accent.withValues(alpha: 0.16),
        accent: mood.accent,
        secondaryAccent: mood.secondaryAccent,
        divider: Colors.white.withValues(alpha: 0.08),
      );
    }
    return ReimixThemeColors(
      glassFill: Colors.white.withValues(alpha: 0.72),
      glassBorder: mood.accent.withValues(alpha: 0.16),
      surfaceElevated: mood.surfaceTintLight,
      textPrimary: const Color(0xFF281A22),
      textSecondary: const Color(0xFF755D6B),
      shimmerBase: mood.accent.withValues(alpha: 0.10),
      shimmerHighlight: mood.accent.withValues(alpha: 0.22),
      cardShadow: mood.accent.withValues(alpha: 0.18),
      accent: mood.accent,
      secondaryAccent: mood.secondaryAccent,
      divider: mood.accent.withValues(alpha: 0.14),
    );
  }

  @override
  ReimixThemeColors copyWith({
    Color? glassFill,
    Color? glassBorder,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? shimmerBase,
    Color? shimmerHighlight,
    Color? cardShadow,
    Color? accent,
    Color? secondaryAccent,
    Color? divider,
  }) {
    return ReimixThemeColors(
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      shimmerBase: shimmerBase ?? this.shimmerBase,
      shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
      cardShadow: cardShadow ?? this.cardShadow,
      accent: accent ?? this.accent,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      divider: divider ?? this.divider,
    );
  }

  @override
  ReimixThemeColors lerp(ThemeExtension<ReimixThemeColors>? other, double t) {
    if (other is! ReimixThemeColors) return this;
    return ReimixThemeColors(
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      shimmerBase: Color.lerp(shimmerBase, other.shimmerBase, t)!,
      shimmerHighlight: Color.lerp(shimmerHighlight, other.shimmerHighlight, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => buildTheme(Brightness.light, MoodType.calm);
  static ThemeData get dark => buildTheme(Brightness.dark, MoodType.calm);

  static ThemeData buildTheme(Brightness brightness, MoodType mood) {
    final isDark = brightness == Brightness.dark;
    final moodColors = MoodTheme.of(mood);
    final ext = ReimixThemeColors._build(brightness, moodColors);
    final bg = moodColors.backgroundFor(brightness);
    final surface = isDark ? moodColors.surfaceTintDark : Colors.white;

    final colorScheme = isDark
        ? ColorScheme.dark(
            primary: moodColors.accent,
            secondary: moodColors.secondaryAccent,
            tertiary: moodColors.accent,
            surface: surface,
            onPrimary: Colors.white,
            onSurface: ext.textPrimary,
          )
        : ColorScheme.light(
            primary: moodColors.accent,
            secondary: moodColors.secondaryAccent,
            tertiary: moodColors.accent,
            surface: surface,
            onPrimary: Colors.white,
            onSurface: ext.textPrimary,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: bg,
      colorScheme: colorScheme,
      extensions: [ext],
      textTheme: _textTheme(ext.textPrimary, ext.textSecondary),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: ext.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: GoogleFonts.nunito(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: ext.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppDimensions.radiusCard)),
        ),
      ),
      dividerColor: ext.divider,
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? moodColors.surfaceTintDark : AppColorsLight.primary,
        selectedColor: moodColors.accent,
        labelStyle: GoogleFonts.nunito(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ext.textPrimary,
        ),
        shape: const StadiumBorder(),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: moodColors.accent,
        inactiveTrackColor: ext.divider,
        thumbColor: moodColors.accent,
        overlayColor: moodColors.accent.withValues(alpha: 0.14),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : ext.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? moodColors.accent
              : ext.divider.withValues(alpha: 0.8),
        ),
      ),
      iconTheme: IconThemeData(
        color: ext.textPrimary,
        size: AppDimensions.iconAction,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }

  static TextTheme _textTheme(Color primary, Color secondary) => TextTheme(
    headlineLarge: GoogleFonts.nunito(
      fontSize: 28,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
      color: primary,
    ),
    headlineMedium: GoogleFonts.nunito(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: primary,
    ),
    titleLarge: GoogleFonts.nunito(fontSize: 18, fontWeight: FontWeight.w700, color: primary),
    titleMedium: GoogleFonts.nunito(fontSize: 15, fontWeight: FontWeight.w600, color: primary),
    bodyMedium: GoogleFonts.nunito(fontSize: 13.5, fontWeight: FontWeight.w500, color: secondary),
    bodySmall: GoogleFonts.nunito(fontSize: 12, fontWeight: FontWeight.w500, color: secondary),
    labelSmall: GoogleFonts.nunito(fontSize: 11.5, fontWeight: FontWeight.w600, color: secondary),
  );
}
