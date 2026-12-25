import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Nunito-based typography scale with tabular figure support for timers/metrics.
class AppTextStyles {
  AppTextStyles._();

  static TextStyle headlineLarge({Color? color}) => GoogleFonts.nunito(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    color: color ?? AppColorsLight.onBackground,
  );

  static TextStyle headlineMedium({Color? color}) => GoogleFonts.nunito(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: color ?? AppColorsLight.onBackground,
  );

  static TextStyle titleLarge({Color? color}) => GoogleFonts.nunito(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: color ?? AppColorsLight.onBackground,
  );

  static TextStyle titleMedium({Color? color}) => GoogleFonts.nunito(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: color ?? AppColorsLight.onBackground,
  );

  static TextStyle bodyMedium({Color? color}) => GoogleFonts.nunito(
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    color: color ?? AppColorsLight.subtext,
  );

  static TextStyle bodySmall({Color? color}) => GoogleFonts.nunito(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: color ?? AppColorsLight.subtext,
  );

  static TextStyle labelSmall({Color? color}) => GoogleFonts.nunito(
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    color: color ?? AppColorsLight.subtext,
  );

  static TextStyle labelMedium({Color? color}) => GoogleFonts.nunito(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    color: color ?? AppColorsLight.subtext,
  );

  static TextStyle numeric({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
  }) => GoogleFonts.nunito(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color ?? AppColorsLight.subtext,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
