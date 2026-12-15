import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BirdVoiceColors {
  static const forest = Color(0xFF12372A);
  static const forestMid = Color(0xFF1C4A35);
  static const forestLight = Color(0xFF265F40);
  static const leaf = Color(0xFF4F8A5B);
  static const cream = Color(0xFFF3EFE2);
  static const card = Color(0xFFFFFDF6);
  static const chip = Color(0xFFF7F3E6);
  static const line = Color(0xFFC9C3AE);
  static const gold = Color(0xFFE8B54A);
  static const ink = Color(0xFF1D2B22);
  static const muted = Color(0xFF52604F);
  static const goodBg = Color(0xFFDCEDD2);
  static const goodFg = Color(0xFF1F5A22);
  static const warnBg = Color(0xFFFBEBC4);
  static const warnFg = Color(0xFF6E4B00);

  /// One colour per detected species on the soundscape timeline.
  static const lanes = [
    Color(0xFF3F8F3A),
    Color(0xFF8A6D3B),
    Color(0xFF10798C),
    Color(0xFFA4481F),
    Color(0xFF6B5B95),
  ];
}

TextStyle serif(
  double size, {
  Color color = BirdVoiceColors.ink,
  FontWeight weight = FontWeight.w700,
  double? height,
}) => GoogleFonts.fraunces(
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
);

ThemeData birdVoiceTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: BirdVoiceColors.forest,
      surface: BirdVoiceColors.cream,
    ),
    scaffoldBackgroundColor: BirdVoiceColors.cream,
  );
  // Apply Nunito Sans style by style. This avoids GoogleFonts.*TextTheme(),
  // whose TextTheme type clashes with Flutter's on some package versions.
  final t = base.textTheme.apply(
    bodyColor: BirdVoiceColors.ink,
    displayColor: BirdVoiceColors.ink,
  );
  TextStyle? sans(TextStyle? s) =>
      s == null ? null : GoogleFonts.nunitoSans(textStyle: s);
  return base.copyWith(
    textTheme: t.copyWith(
      displayLarge: sans(t.displayLarge),
      displayMedium: sans(t.displayMedium),
      displaySmall: sans(t.displaySmall),
      headlineLarge: sans(t.headlineLarge),
      headlineMedium: sans(t.headlineMedium),
      headlineSmall: sans(t.headlineSmall),
      titleLarge: sans(t.titleLarge),
      titleMedium: sans(t.titleMedium),
      titleSmall: sans(t.titleSmall),
      bodyLarge: sans(t.bodyLarge),
      bodyMedium: sans(t.bodyMedium),
      bodySmall: sans(t.bodySmall),
      labelLarge: sans(t.labelLarge),
      labelMedium: sans(t.labelMedium),
      labelSmall: sans(t.labelSmall),
    ),
  );
}
