import 'package:flutter/material.dart';

/// Design tokens of the "field scanner" look: a field-green header, white cards on a pale ground, and the
/// yellow of an IPM sticky trap for the main action. Berry red means only "talk to an expert" or "stop".
/// Light only: the app is used outdoors in daylight.
abstract final class C {
  static const leaf = Color(0xFF0F3D2E); // header, primary text buttons, ladder markers
  static const leafDeep = Color(0xFF0B2B20); // scan card, dark screens
  static const ground = Color(0xFFF3F5EF);
  static const card = Color(0xFFFFFFFF);
  static const line = Color(0xFFDCE2D8);
  static const lineSoft = Color(0xFFE6EBE3);
  static const ink = Color(0xFF13201A);
  static const muted = Color(0xFF5B6B62);
  static const sage = Color(0xFFB9CBBF); // ladder rail, chip borders, text on dark green
  static const chip = Color(0xFFE7EEE4);
  static const trap = Color(0xFFF5D000);
  static const trapInk = Color(0xFF1A1A00);
  static const trapSoft = Color(0xFFFFF6C2);
  static const trapSoftInk = Color(0xFF4A3F00);
  static const berry = Color(0xFFC0283E);
  static const berryText = Color(0xFFA51F34);
  static const backdrop = Color(0xFFD9E0D2); // outside the phone column on wide screens
}

const body = 'Atkinson';

/// Archivo, widened like lettering on farm equipment. Used for screen titles and verdicts only.
TextStyle display(double size, {double width = 118, Color color = C.ink, double height = 1.05}) => TextStyle(
  fontFamily: 'Archivo',
  fontSize: size,
  height: height,
  color: color,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.015 * size,
  fontVariations: [FontVariation('wdth', width), const FontVariation('wght', 800)],
);

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: C.leaf,
    onPrimary: Colors.white,
    secondary: C.trap,
    onSecondary: C.trapInk,
    error: C.berry,
    surface: C.ground,
    onSurface: C.ink,
    outline: C.line,
  );
  const text = TextTheme(
    titleLarge: TextStyle(fontFamily: body, fontWeight: FontWeight.w700, fontSize: 18, color: C.ink),
    titleMedium: TextStyle(fontFamily: body, fontWeight: FontWeight.w700, fontSize: 16, color: C.ink),
    bodyLarge: TextStyle(fontFamily: body, fontSize: 16, height: 1.5, color: C.ink),
    bodyMedium: TextStyle(fontFamily: body, fontSize: 15, height: 1.45, color: C.ink),
    bodySmall: TextStyle(fontFamily: body, fontSize: 13, height: 1.4, color: C.muted),
    labelLarge: TextStyle(fontFamily: body, fontWeight: FontWeight.w700, fontSize: 16),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: c, width: w),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: body,
    textTheme: text,
    scaffoldBackgroundColor: C.ground,
    dividerColor: C.lineSoft,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.trap,
        foregroundColor: C.trapInk,
        minimumSize: const Size.fromHeight(54),
        shape: shape,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.leaf,
        backgroundColor: C.card,
        minimumSize: const Size.fromHeight(54),
        side: const BorderSide(color: C.leaf, width: 1.5),
        shape: shape,
        textStyle: text.labelLarge,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: C.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: C.trap,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: body,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: s.contains(WidgetState.selected) ? C.leaf : C.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? C.trapInk : C.muted),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Color(0xFFCBD3C6),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.card,
      border: field(C.line),
      enabledBorder: field(C.line),
      focusedBorder: field(C.leaf, 2),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.ink,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(fontFamily: body, color: Colors.white),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.leaf, linearTrackColor: C.lineSoft),
  );
}
