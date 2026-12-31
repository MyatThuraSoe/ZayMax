import 'package:material_ui/material_ui.dart';
import 'package:zaymax/core/theme/chart_colors.dart';

abstract final class AppColors {
  static const primary = Color(0xFF155EEF);
  static const secondary = Color(0xFF0E9384);
  static const danger = Color(0xFFD92D20);
  static const dashboard = Color(0xFF6258C7);
  static const sales = Color(0xFF1570EF);
  static const orders = Color(0xFFD97706);
  static const deliveries = Color(0xFF0284A8);
  static const customers = Color(0xFF7A56C5);
  static const purchases = Color(0xFFCB5A16);
  static const products = Color(0xFF00877D);
  static const inventory = Color(0xFF168A5B);
  static const expenses = Color(0xFFD92D20);
  static const reports = Color(0xFF6941C6);
  static const accounting = Color(0xFF344FA1);
  static const branches = Color(0xFF2E7D5B);
  static const settings = Color(0xFF475467);
  static const information = Color(0xFF3B82B8);
  static const lightBackground = Color(0xFFF7F9FC);
  static const darkBackground = Color(0xFF0C111D);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() => _theme(Brightness.light);
  static ThemeData dark() => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      error: AppColors.danger,
      surface: isDark ? const Color(0xFF161B26) : Colors.white,
    );
    final border = isDark ? const Color(0xFF333741) : const Color(0xFFE4E7EC);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      fontFamily: 'Segoe UI',
      visualDensity: VisualDensity.standard,
      extensions: <ThemeExtension<dynamic>>[
        isDark ? ChartColors.dark() : ChartColors.light(),
      ],
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        labelType: NavigationRailLabelType.all,
      ),
      dividerColor: border,
    );
  }
}
