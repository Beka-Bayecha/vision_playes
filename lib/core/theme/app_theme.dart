import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const blue = Color(0xFF1A8CFF);
  static const cyan = Color(0xFF2878DF);
  static const danger = Color(0xFFFF6B79);
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.backgroundSecondary,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
  });

  final Color background;
  final Color backgroundSecondary;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;

  static const dark = AppPalette(
    background: Color(0xFF080D18),
    backgroundSecondary: Color(0xFF111B2C),
    surface: Color(0xFF17243A),
    textPrimary: Color(0xFFF5F8FF),
    textSecondary: Color(0xFF929FB4),
    border: Color(0xFF263750),
  );

  static const light = AppPalette(
    background: Color(0xFFF9FAFF),
    backgroundSecondary: Color(0xFFFFFFFF),
    surface: Color(0xFFF0F3F8),
    textPrimary: Color(0xFF07182D),
    textSecondary: Color(0xFF56657A),
    border: Color(0xFFD8DFEA),
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? backgroundSecondary,
    Color? surface,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
  }) {
    return AppPalette(
      background: background ?? this.background,
      backgroundSecondary: backgroundSecondary ?? this.backgroundSecondary,
      surface: surface ?? this.surface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      backgroundSecondary: Color.lerp(
        backgroundSecondary,
        other.backgroundSecondary,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

abstract final class AppTheme {
  static final dark = _build(AppPalette.dark, Brightness.dark);
  static final light = _build(AppPalette.light, Brightness.light);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: AppColors.blue,
            brightness: brightness,
            surface: palette.backgroundSecondary,
          ).copyWith(
            primary: AppColors.blue,
            secondary: AppColors.cyan,
            surface: palette.backgroundSecondary,
            onSurface: palette.textPrimary,
          ),
      extensions: [palette],
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: palette.textPrimary,
          fontSize: 30,
          fontWeight: FontWeight.w700,
          height: 1.15,
          letterSpacing: -0.8,
        ),
        headlineSmall: TextStyle(
          color: palette.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          color: palette.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: palette.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: palette.textPrimary,
          fontSize: 15,
          height: 1.5,
        ),
        bodyMedium: TextStyle(
          color: palette.textSecondary,
          fontSize: 13,
          height: 1.5,
        ),
        labelSmall: TextStyle(
          color: palette.textSecondary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.backgroundSecondary,
        indicatorColor: AppColors.blue.withValues(alpha: 0.15),
        height: 72,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.blue
                : palette.textSecondary,
            size: 23,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? palette.textPrimary
                : palette.textSecondary,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w400,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.blue,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      dividerColor: palette.border,
    );
  }
}
