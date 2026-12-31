import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  for (final (name, theme, colors) in [
    ('light', AppTheme.light, DeskColors.light),
    ('dark', AppTheme.dark, DeskColors.dark),
  ]) {
    testWidgets('$name theme exposes its colours through context.desk', (
      tester,
    ) async {
      late DeskColors seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              seen = context.desk;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen.page, colors.page);
      expect(theme.scaffoldBackgroundColor, colors.page);
      expect(theme.textTheme.bodyMedium!.fontFamily, AppTheme.bodyFont);
      expect(theme.textTheme.titleLarge!.fontFamily, AppTheme.headingFont);
    });

    test('$name text is readable on its backgrounds', () {
      for (final (label, foreground, background) in [
        ('primary on page', colors.textPrimary, colors.page),
        ('primary on surface', colors.textPrimary, colors.surface),
        ('secondary on surface', colors.textSecondary, colors.surface),
        ('on accent', colors.accentForeground, colors.accent),
        ('on button', colors.btnFg, colors.btn),
        ('on error', colors.textInverse, colors.error),
        ('on success', colors.textInverse, colors.success),
        ('error on surface', colors.error, colors.surface),
      ]) {
        expect(
          _contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: label,
        );
      }
    });

    test('$name disabled buttons still show their spinner', () {
      final style = theme.filledButtonTheme.style!;
      const disabled = {WidgetState.disabled};
      final background = Color.alphaBlend(
        style.backgroundColor!.resolve(disabled)!,
        colors.surface,
      );
      expect(
        _contrast(style.foregroundColor!.resolve(disabled)!, background),
        greaterThanOrEqualTo(2.5),
      );
    });
  }
}
