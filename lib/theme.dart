import 'package:flutter/material.dart';

/// Палитра приложения: спокойный зелёный, тёплый фон, аккуратные акценты.
class AppColors {
  static const background = Color(0xFFF4F6F1);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF15231C);
  static const inkSoft = Color(0xFF5D6E63);
  static const inkFaint = Color(0xFF93A197);
  static const brand = Color(0xFF166534);
  static const brandDeep = Color(0xFF0A3B21);
  static const teal = Color(0xFF0F766E);
  static const lime = Color(0xFFDCFCE7);
  static const line = Color(0xFFE4E9E1);
  static const amber = Color(0xFFF59E0B);
  static const danger = Color(0xFFC62828);
}

/// Цвет уровня риска (0 — безопасно, 4 — высокий риск).
Color riskColor(int risk) {
  switch (risk) {
    case 0:
      return const Color(0xFF2E7D32);
    case 1:
      return const Color(0xFF6FA92F);
    case 2:
      return const Color(0xFFE0A100);
    case 3:
      return const Color(0xFFEF6C00);
    case 4:
      return const Color(0xFFC62828);
    default:
      return const Color(0xFF8A9690);
  }
}

/// Мягкая подложка под цвет уровня риска.
Color riskSoftColor(int risk) {
  switch (risk) {
    case 0:
      return const Color(0xFFE7F5E8);
    case 1:
      return const Color(0xFFF0F7E2);
    case 2:
      return const Color(0xFFFFF6DD);
    case 3:
      return const Color(0xFFFFEDE0);
    case 4:
      return const Color(0xFFFCE7E7);
    default:
      return const Color(0xFFEEF1EF);
  }
}

const List<String> kRiskLabels = <String>[
  'Безопасно',
  'Низкий риск',
  'Умеренный риск',
  'Повышенный риск',
  'Высокий риск',
];

const List<String> kRiskDescriptions = <String>[
  'Простые природные вещества и соли, которые веками используются в еде.',
  'Хорошо изучены, допустимое потребление высокое, реакции редки.',
  'Разрешены, но возможны реакции у чувствительных групп или при превышении дозы.',
  'Есть подтверждённые данные о нежелательных эффектах или ограничения в ряде стран.',
  'Запрещены в ЕС или связаны с серьёзными рисками для здоровья.',
];

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.brand,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.brand,
        secondary: AppColors.teal,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
        error: AppColors.danger,
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: 'Inter',
    splashFactory: InkSparkle.splashFactory,
  );

  final textTheme = base.textTheme
      .apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
        fontFamily: 'Inter',
      )
      .copyWith(
        displayLarge: const TextStyle(
          fontSize: 48,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.5,
          height: 1,
        ),
        headlineSmall: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
          height: 1.2,
        ),
        titleLarge: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        bodyLarge: const TextStyle(fontSize: 15, height: 1.45),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.45),
        bodySmall: const TextStyle(fontSize: 12.5, height: 1.4),
        labelLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      );

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      iconTheme: IconThemeData(color: AppColors.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.brand,
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: AppColors.inkFaint, fontSize: 14.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.brand, width: 1.6),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: AppColors.lime,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (Set<WidgetState> states) => TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? AppColors.brand
              : AppColors.inkSoft,
        ),
      ),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.lime,
      selectedIconTheme: IconThemeData(color: AppColors.brand),
      unselectedIconTheme: IconThemeData(color: AppColors.inkSoft),
      selectedLabelTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: AppColors.brand,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: AppColors.inkSoft,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: 'Inter',
        color: Colors.white,
        fontSize: 14,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
    ),
  );
}
