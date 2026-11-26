import 'package:flutter/material.dart';

/// Couleurs sémantiques (statuts, sévérités) disponibles via `context.appColors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color muted;
  final Color dropZone;

  const AppColors({
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.muted,
    required this.dropZone,
  });

  static const light = AppColors(
    success: Color(0xFF2E7D4F),
    warning: Color(0xFFB26A00),
    danger: Color(0xFFC62828),
    info: Color(0xFF2F5D8A),
    muted: Color(0xFF6B7280),
    dropZone: Color(0xFFEFF4F3),
  );

  static const dark = AppColors(
    success: Color(0xFF6FCF97),
    warning: Color(0xFFF2B24C),
    danger: Color(0xFFEF7A7A),
    info: Color(0xFF8AB4E0),
    muted: Color(0xFF9CA3AF),
    dropZone: Color(0xFF1C2524),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => t < 0.5 ? this : (other as AppColors? ?? this);
}

extension AppColorsX on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>() ?? AppColors.light;
}

abstract final class AppTheme {
  static const _seed = Color(0xFF2F6F68);

  static ThemeData light() => _build(Brightness.light, AppColors.light);
  static ThemeData dark() => _build(Brightness.dark, AppColors.dark);

  static ThemeData _build(Brightness brightness, AppColors colors) {
    final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    return base.copyWith(
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}

/// Largeur de téléphone : actions regroupées dans des menus, filtres en panneau.
bool isCompactWidth(BuildContext context) => MediaQuery.sizeOf(context).width < 600;
