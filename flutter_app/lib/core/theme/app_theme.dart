import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

class AppTheme {
  AppTheme._();

  static const bodyFont = 'Source Sans 3';
  static const headingFont = 'Outfit';

  static ThemeData get light => _build(DeskColors.light, Brightness.light);
  static ThemeData get dark => _build(DeskColors.dark, Brightness.dark);

  static ThemeData _build(DeskColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.accentForeground,
      primaryContainer: c.accentSubtle,
      onPrimaryContainer: c.textPrimary,
      secondary: c.accent,
      onSecondary: c.accentForeground,
      secondaryContainer: c.accentSubtle,
      onSecondaryContainer: c.textPrimary,
      tertiary: c.info,
      onTertiary: c.textInverse,
      error: c.error,
      onError: c.textInverse,
      surface: c.surface,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surfaceElevated,
      surfaceContainerHigh: c.surfaceElevated,
      surfaceContainerHighest: c.surfaceElevated,
      outline: c.borderStrong,
      outlineVariant: c.border,
      inverseSurface: c.textPrimary,
      onInverseSurface: c.textInverse,
      inversePrimary: c.accentSubtle,
    );

    final base = ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: bodyFont,
    );
    // Outfit has no rupee sign.
    TextStyle? heading(TextStyle? style) => style?.copyWith(
      fontFamily: headingFont,
      fontFamilyFallback: const [bodyFont],
      fontWeight: FontWeight.w600,
    );
    final text = base.textTheme.apply(
      bodyColor: c.textPrimary,
      displayColor: c.textPrimary,
    );
    final textTheme = text.copyWith(
      displayLarge: heading(text.displayLarge),
      displayMedium: heading(text.displayMedium),
      displaySmall: heading(text.displaySmall),
      headlineLarge: heading(text.headlineLarge),
      headlineMedium: heading(text.headlineMedium),
      headlineSmall: heading(text.headlineSmall),
      titleLarge: heading(text.titleLarge),
    );

    const radius = BorderRadius.all(Radius.circular(8));
    const shape = RoundedRectangleBorder(borderRadius: radius);
    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: color, width: width),
        );
    const buttonText = TextStyle(
      fontFamily: bodyFont,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );

    return base.copyWith(
      extensions: [c],
      textTheme: textTheme,
      scaffoldBackgroundColor: c.page,
      dividerColor: c.border,
      dividerTheme: DividerThemeData(color: c.border, space: 1, thickness: 1),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: c.border)),
        titleTextStyle: TextStyle(
          fontFamily: headingFont,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: c.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: c.border),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.surface,
        hintStyle: TextStyle(color: c.textMuted),
        labelStyle: TextStyle(color: c.textSecondary),
        border: inputBorder(c.border),
        enabledBorder: inputBorder(c.border),
        focusedBorder: inputBorder(c.accent, 1.5),
        errorBorder: inputBorder(c.error),
        focusedErrorBorder: inputBorder(c.error, 1.5),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.btn,
          foregroundColor: c.btnFg,
          disabledBackgroundColor: c.btn.withValues(alpha: 0.55),
          disabledForegroundColor: c.btnFg,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.btn,
          foregroundColor: c.btnFg,
          disabledBackgroundColor: c.btn.withValues(alpha: 0.55),
          disabledForegroundColor: c.btnFg,
          elevation: 0,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surface,
          foregroundColor: c.textPrimary,
          side: BorderSide(color: c.border),
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.btn,
        foregroundColor: c.btnFg,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.accentSubtle,
        checkmarkColor: c.accent,
        side: BorderSide(color: c.border),
        shape: shape,
        labelStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 13,
          color: c.textPrimary,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.accentSubtle,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? c.accent
                : c.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: bodyFont,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? c.accent
                : c.textSecondary,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: c.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.textPrimary,
        contentTextStyle: TextStyle(
          fontFamily: bodyFont,
          fontSize: 14,
          color: c.textInverse,
        ),
        shape: shape,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    );
  }
}
