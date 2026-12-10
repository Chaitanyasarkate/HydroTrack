import 'package:material_ui/material_ui.dart';

/// Custom semantic colors for HydroTrack hydration visualizations.
@immutable
class HydroColors extends ThemeExtension<HydroColors> {
  const HydroColors({
    required this.waterTop,
    required this.waterBottom,
    required this.waterFoam,
    required this.bottleGlass,
    required this.bottleOutline,
    required this.ringTrack,
    required this.success,
    required this.cardBorder,
  });

  final Color waterTop;
  final Color waterBottom;
  final Color waterFoam;
  final Color bottleGlass;
  final Color bottleOutline;
  final Color ringTrack;
  final Color success;
  final Color cardBorder;

  static const light = HydroColors(
    waterTop: Color(0xFF38BDF8),
    waterBottom: Color(0xFF0284C7),
    waterFoam: Color(0xFFE0F2FE),
    bottleGlass: Color(0x66FFFFFF),
    bottleOutline: Color(0xFFBAE6FD),
    ringTrack: Color(0xFFE0F2FE),
    success: Color(0xFF10B981),
    cardBorder: Color(0xFFE2EEF8),
  );

  static const dark = HydroColors(
    waterTop: Color(0xFF38BDF8),
    waterBottom: Color(0xFF0369A1),
    waterFoam: Color(0xFFBAE6FD),
    bottleGlass: Color(0x261E3A5F),
    bottleOutline: Color(0xFF1E4976),
    ringTrack: Color(0xFF172E4A),
    success: Color(0xFF34D399),
    cardBorder: Color(0xFF1B3352),
  );

  @override
  HydroColors copyWith({
    Color? waterTop,
    Color? waterBottom,
    Color? waterFoam,
    Color? bottleGlass,
    Color? bottleOutline,
    Color? ringTrack,
    Color? success,
    Color? cardBorder,
  }) {
    return HydroColors(
      waterTop: waterTop ?? this.waterTop,
      waterBottom: waterBottom ?? this.waterBottom,
      waterFoam: waterFoam ?? this.waterFoam,
      bottleGlass: bottleGlass ?? this.bottleGlass,
      bottleOutline: bottleOutline ?? this.bottleOutline,
      ringTrack: ringTrack ?? this.ringTrack,
      success: success ?? this.success,
      cardBorder: cardBorder ?? this.cardBorder,
    );
  }

  @override
  HydroColors lerp(ThemeExtension<HydroColors>? other, double t) {
    if (other is! HydroColors) return this;
    return HydroColors(
      waterTop: Color.lerp(waterTop, other.waterTop, t) ?? waterTop,
      waterBottom: Color.lerp(waterBottom, other.waterBottom, t) ?? waterBottom,
      waterFoam: Color.lerp(waterFoam, other.waterFoam, t) ?? waterFoam,
      bottleGlass: Color.lerp(bottleGlass, other.bottleGlass, t) ?? bottleGlass,
      bottleOutline:
          Color.lerp(bottleOutline, other.bottleOutline, t) ?? bottleOutline,
      ringTrack: Color.lerp(ringTrack, other.ringTrack, t) ?? ringTrack,
      success: Color.lerp(success, other.success, t) ?? success,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t) ?? cardBorder,
    );
  }
}

/// Application theme definitions using the offline bundled Poppins font family.
abstract final class AppTheme {
  static const Color primaryBlue = Color(0xFF0284C7);
  static const Color accentCyan = Color(0xFF06B6D4);
  static const Color skyLight = Color(0xFF38BDF8);
  static const String _fontFamily = 'Poppins';

  static ThemeData lightTheme({bool useGoogleFonts = true}) {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: primaryBlue,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFE0F2FE),
      onPrimaryContainer: Color(0xFF0C4A6E),
      secondary: accentCyan,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFCFFAFE),
      onSecondaryContainer: Color(0xFF164E63),
      tertiary: Color(0xFF10B981),
      onTertiary: Colors.white,
      error: Color(0xFFEF4444),
      onError: Colors.white,
      surface: Colors.white,
      onSurface: Color(0xFF0F172A),
      surfaceContainerHighest: Color(0xFFEBF4FB),
      onSurfaceVariant: Color(0xFF475569),
      outline: Color(0xFFCBD5E1),
      outlineVariant: Color(0xFFE2E8F0),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFFF3F8FC),
      hydroColors: HydroColors.light,
      useBundledFont: useGoogleFonts,
    );
  }

  static ThemeData darkTheme({bool useGoogleFonts = true}) {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: skyLight,
      onPrimary: Color(0xFF082F49),
      primaryContainer: Color(0xFF0C4A6E),
      onPrimaryContainer: Color(0xFFE0F2FE),
      secondary: Color(0xFF22D3EE),
      onSecondary: Color(0xFF083344),
      secondaryContainer: Color(0xFF155E75),
      onSecondaryContainer: Color(0xFFCFFAFE),
      tertiary: Color(0xFF34D399),
      onTertiary: Color(0xFF064E3B),
      error: Color(0xFFF87171),
      onError: Color(0xFF450A0A),
      surface: Color(0xFF0F1E32),
      onSurface: Color(0xFFF1F5F9),
      surfaceContainerHighest: Color(0xFF162A45),
      onSurfaceVariant: Color(0xFF94A3B8),
      outline: Color(0xFF334155),
      outlineVariant: Color(0xFF1E293B),
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF08111E),
      hydroColors: HydroColors.dark,
      useBundledFont: useGoogleFonts,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBackgroundColor,
    required HydroColors hydroColors,
    required bool useBundledFont,
  }) {
    final fontFamily = useBundledFont ? _fontFamily : null;
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      fontFamily: fontFamily,
    );

    final baseText = base.textTheme.apply(fontFamily: fontFamily);
    final textTheme = baseText.copyWith(
      displayLarge: baseText.displayLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      displayMedium: baseText.displayMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      displaySmall: baseText.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      headlineLarge: baseText.headlineLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(
        color: colorScheme.onSurface,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      labelLarge: baseText.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    );

    return base.copyWith(
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[hydroColors],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: colorScheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: hydroColors.cardBorder, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          final isSelected = states.contains(WidgetState.selected);
          final color = isSelected
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant;
          final weight = isSelected ? FontWeight.w700 : FontWeight.w500;
          return TextStyle(
            fontFamily: fontFamily,
            fontSize: 12,
            fontWeight: weight,
            color: color,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}

extension HydroThemeExtension on BuildContext {
  HydroColors get hydroColors =>
      Theme.of(this).extension<HydroColors>() ?? HydroColors.light;
}
