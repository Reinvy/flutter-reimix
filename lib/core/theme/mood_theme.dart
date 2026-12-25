import 'package:flutter/material.dart';

/// The five mood types supported by Reimix.
enum MoodType { calm, sad, energetic, night, focus }

/// Rich per-mood visual tokens driving Reimix 2.0's atmospheric mesh & cards.
class MoodTheme {
  MoodTheme._();

  static MoodColors of(MoodType mood) {
    switch (mood) {
      case MoodType.calm:
        return const MoodColors(
          lightBackground: Color(0xFFFFF5F8),
          darkBackground: Color(0xFF1A1418),
          accent: Color(0xFFFF7AA2),
          secondaryAccent: Color(0xFFFFB5C8),
          orbPrimary: Color(0xFFFF8DB0),
          orbSecondary: Color(0xFFF3B8FF),
          gradientColors: [Color(0xFFFF7AA2), Color(0xFFF48FB1)],
          surfaceTintLight: Color(0xFFFFF9FB),
          surfaceTintDark: Color(0xFF281F25),
        );
      case MoodType.sad:
        return const MoodColors(
          lightBackground: Color(0xFFF2F6FF),
          darkBackground: Color(0xFF111524),
          accent: Color(0xFF6B93FF),
          secondaryAccent: Color(0xFFA6BEFF),
          orbPrimary: Color(0xFF7AA2FF),
          orbSecondary: Color(0xFF6BE5F5),
          gradientColors: [Color(0xFF6B93FF), Color(0xFF536DFE)],
          surfaceTintLight: Color(0xFFF8FAFF),
          surfaceTintDark: Color(0xFF1B2138),
        );
      case MoodType.energetic:
        return const MoodColors(
          lightBackground: Color(0xFFFFF7F0),
          darkBackground: Color(0xFF1D1510),
          accent: Color(0xFFFF6D3B),
          secondaryAccent: Color(0xFFFFB067),
          orbPrimary: Color(0xFFFF7A45),
          orbSecondary: Color(0xFFFFC14D),
          gradientColors: [Color(0xFFFF6D3B), Color(0xFFFF3D6E)],
          surfaceTintLight: Color(0xFFFFFAF6),
          surfaceTintDark: Color(0xFF2B1F18),
        );
      case MoodType.night:
        return const MoodColors(
          lightBackground: Color(0xFFF3F1FC),
          darkBackground: Color(0xFF0B0D16),
          accent: Color(0xFF9C84F5),
          secondaryAccent: Color(0xFFC5B6FF),
          orbPrimary: Color(0xFF8B6EF3),
          orbSecondary: Color(0xFF5A9BFF),
          gradientColors: [Color(0xFF7F63F4), Color(0xFF4A3F9B)],
          surfaceTintLight: Color(0xFFF8F6FE),
          surfaceTintDark: Color(0xFF171A2B),
        );
      case MoodType.focus:
        return const MoodColors(
          lightBackground: Color(0xFFF2FAF5),
          darkBackground: Color(0xFF0F1914),
          accent: Color(0xFF46B37E),
          secondaryAccent: Color(0xFF92DDB5),
          orbPrimary: Color(0xFF40B982),
          orbSecondary: Color(0xFF52C5D8),
          gradientColors: [Color(0xFF3CAE78), Color(0xFF1E88A8)],
          surfaceTintLight: Color(0xFFF7FCF9),
          surfaceTintDark: Color(0xFF182820),
        );
    }
  }
}

/// Complete color & gradient token set for a single mood state.
class MoodColors {
  final Color lightBackground;
  final Color darkBackground;
  final Color accent;
  final Color secondaryAccent;
  final Color orbPrimary;
  final Color orbSecondary;
  final List<Color> gradientColors;
  final Color surfaceTintLight;
  final Color surfaceTintDark;

  const MoodColors({
    required this.lightBackground,
    required this.darkBackground,
    required this.accent,
    required this.secondaryAccent,
    required this.orbPrimary,
    required this.orbSecondary,
    required this.gradientColors,
    required this.surfaceTintLight,
    required this.surfaceTintDark,
  });

  Color backgroundFor(Brightness brightness) =>
      brightness == Brightness.light ? lightBackground : darkBackground;

  Color surfaceTintFor(Brightness brightness) =>
      brightness == Brightness.light ? surfaceTintLight : surfaceTintDark;

  LinearGradient get primaryGradient => LinearGradient(
    colors: gradientColors,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
