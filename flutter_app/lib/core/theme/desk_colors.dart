import 'package:material_ui/material_ui.dart';

/// Ledger Desk palette, mirrored from frontend/app/globals.css.
class DeskColors extends ThemeExtension<DeskColors> {
  const DeskColors({
    required this.page,
    required this.surface,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.textInverse,
    required this.border,
    required this.borderSubtle,
    required this.borderStrong,
    required this.accent,
    required this.accentHover,
    required this.accentSubtle,
    required this.accentForeground,
    required this.success,
    required this.error,
    required this.warning,
    required this.info,
    required this.btn,
    required this.btnFg,
  });

  final Color page;
  final Color surface;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textInverse;
  final Color border;
  final Color borderSubtle;
  final Color borderStrong;
  final Color accent;
  final Color accentHover;
  final Color accentSubtle;
  final Color accentForeground;
  final Color success;
  final Color error;
  final Color warning;
  final Color info;
  final Color btn;
  final Color btnFg;

  static const light = DeskColors(
    page: Color(0xFFDFECE8),
    surface: Color(0xFFF7FBFA),
    surfaceElevated: Color(0xFFEEF6F3),
    textPrimary: Color(0xFF111318),
    textSecondary: Color(0xFF5C6370),
    textMuted: Color(0xFF8B919C),
    textInverse: Color(0xFFFFFFFF),
    border: Color(0xFFD3E4DF),
    borderSubtle: Color(0xFFE3EFEB),
    borderStrong: Color(0xFFB7CDC6),
    accent: Color(0xFF0F6B62),
    accentHover: Color(0xFF0C5750),
    accentSubtle: Color(0xFFE6F3F1),
    accentForeground: Color(0xFFFFFFFF),
    success: Color(0xFF1B7A4A),
    error: Color(0xFFC0352B),
    warning: Color(0xFFA15C12),
    info: Color(0xFF1D4E89),
    btn: Color(0xFF111318),
    btnFg: Color(0xFFFFFFFF),
  );

  static const dark = DeskColors(
    page: Color(0xFF0E1614),
    surface: Color(0xFF15201D),
    surfaceElevated: Color(0xFF1C2926),
    textPrimary: Color(0xFFECEEF2),
    textSecondary: Color(0xFF9AA1AD),
    textMuted: Color(0xFF6F7682),
    textInverse: Color(0xFF0E1014),
    border: Color(0xFF2A303A),
    borderSubtle: Color(0xFF1E232C),
    borderStrong: Color(0xFF3D4450),
    accent: Color(0xFF4DB6AC),
    accentHover: Color(0xFF6BC7BE),
    accentSubtle: Color(0xFF14302E),
    accentForeground: Color(0xFF0E1014),
    success: Color(0xFF3DBA74),
    error: Color(0xFFF07167),
    warning: Color(0xFFE0A454),
    info: Color(0xFF7EB0E0),
    btn: Color(0xFF4DB6AC),
    btnFg: Color(0xFF0E1014),
  );

  @override
  DeskColors copyWith() => this;

  @override
  DeskColors lerp(DeskColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return DeskColors(
      page: mix(page, other.page),
      surface: mix(surface, other.surface),
      surfaceElevated: mix(surfaceElevated, other.surfaceElevated),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      textInverse: mix(textInverse, other.textInverse),
      border: mix(border, other.border),
      borderSubtle: mix(borderSubtle, other.borderSubtle),
      borderStrong: mix(borderStrong, other.borderStrong),
      accent: mix(accent, other.accent),
      accentHover: mix(accentHover, other.accentHover),
      accentSubtle: mix(accentSubtle, other.accentSubtle),
      accentForeground: mix(accentForeground, other.accentForeground),
      success: mix(success, other.success),
      error: mix(error, other.error),
      warning: mix(warning, other.warning),
      info: mix(info, other.info),
      btn: mix(btn, other.btn),
      btnFg: mix(btnFg, other.btnFg),
    );
  }
}

extension DeskContext on BuildContext {
  DeskColors get desk => Theme.of(this).extension<DeskColors>()!;
}
