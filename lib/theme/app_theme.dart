import 'package:flutter/material.dart';

/// Neutral Material 3 light and dark themes, built by the same [_build] so the
/// two can't drift apart. Widgets take their colors from the [ColorScheme].
abstract final class AppTheme {
  static final light = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFF9F9F9),
    surfaceLow: const Color(0xFFFFFFFF),
    surfaceMid: const Color(0xFFEEEEEE),
    surfaceHigh: const Color(0xFFE4E4E4),
    onSurface: const Color(0xFF1B1B1B),
    onSurfaceVariant: const Color(0xFF5C5C5C),
    outline: const Color(0xFF8A8A8A),
    outlineVariant: const Color(0xFFD4D4D4),
    primary: const Color(0xFF1F1F1F),
    onPrimary: const Color(0xFFFFFFFF),
  );

  static final dark = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF121212),
    surfaceLow: const Color(0xFF1B1B1B),
    surfaceMid: const Color(0xFF232323),
    surfaceHigh: const Color(0xFF2E2E2E),
    onSurface: const Color(0xFFE8E8E8),
    onSurfaceVariant: const Color(0xFFA6A6A6),
    outline: const Color(0xFF777777),
    outlineVariant: const Color(0xFF343434),
    primary: const Color(0xFFE8E8E8),
    onPrimary: const Color(0xFF161616),
  );

  /// [base] with the note screen's rounded, filled fields.
  static ThemeData noteFields(ThemeData base) {
    final colors = base.colorScheme;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        enabledBorder: border(colors.outlineVariant),
        focusedBorder: border(colors.primary, 2),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, 2),
      ),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color surface,
    required Color surfaceLow,
    required Color surfaceMid,
    required Color surfaceHigh,
    required Color onSurface,
    required Color onSurfaceVariant,
    required Color outline,
    required Color outlineVariant,
    required Color primary,
    required Color onPrimary,
  }) {
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF808080),
          brightness: brightness,
          dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
        ).copyWith(
          surface: surface,
          surfaceContainerLow: surfaceLow,
          surfaceContainer: surfaceMid,
          surfaceContainerHigh: surfaceHigh,
          onSurface: onSurface,
          onSurfaceVariant: onSurfaceVariant,
          outline: outline,
          outlineVariant: outlineVariant,
          primary: primary,
          onPrimary: onPrimary,
        );

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(4),
          borderSide: BorderSide(color: color, width: width),
        );

    const buttonSize = Size.fromHeight(48);

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: colors,
      scaffoldBackgroundColor: surface,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        enabledBorder: border(outline),
        focusedBorder: border(primary, 2),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, 2),
        hintStyle: TextStyle(color: onSurfaceVariant),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          disabledBackgroundColor: surfaceHigh,
          disabledForegroundColor: onSurfaceVariant,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: buttonSize),
      ),
      chipTheme: ChipThemeData(
        // The dark sheet needs the lighter step to stand out.
        backgroundColor: brightness == Brightness.dark
            ? surfaceHigh
            : surfaceMid,
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceMid,
        indicatorColor: surfaceHigh,
      ),
      dialogTheme: DialogThemeData(backgroundColor: surfaceMid),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: surfaceLow),
    );
  }
}
