import 'package:material_ui/material_ui.dart';

import 'pixel.dart';

abstract final class AppColors {
  static const background = Color(0xFF221A30);
  static const card = Color(0xFF33284A);
  static const emptyDay = Color(0xFF463866);
  static const outline = Color(0xFF57467A);
  static const text = Color(0xFFFFF1D6);
  static const quietText = Color(0xFFC3B4DB);
  static const gold = Color(0xFFFFD35C);
  static const green = Color(0xFF7FD05A);
  static const sky = Color(0xFF5CB8FF);
  static const ember = Color(0xFFFF8A2B);
  static const pink = Color(0xFFF58AC8);
  static const danger = Color(0xFFFF7A6E);
}

const quietStyle = TextStyle(fontSize: 20, color: AppColors.quietText);

Color hexColor(String hex) => Color(0xFF000000 | int.parse(hex, radix: 16));

/// Jersey 10 is drawn small and in one weight, so sizes run larger than usual
/// and nothing asks for bold.
TextTheme _textTheme() {
  TextStyle size(double size) => TextStyle(
    fontFamily: 'Jersey10',
    fontSize: size,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.15,
    color: AppColors.text,
  );
  return TextTheme(
    displayLarge: size(64),
    displayMedium: size(56),
    displaySmall: size(48),
    headlineLarge: size(48),
    headlineMedium: size(40),
    headlineSmall: size(32),
    titleLarge: size(27),
    titleMedium: size(24),
    titleSmall: size(22),
    bodyLarge: size(24),
    bodyMedium: size(24),
    bodySmall: size(20),
    labelLarge: size(24),
    labelMedium: size(20),
    labelSmall: size(18),
  );
}

ThemeData buildTheme() {
  final text = _textTheme();
  const shape = PixelBorder();
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.gold,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.gold,
        onPrimary: AppColors.background,
        surface: AppColors.background,
        onSurface: AppColors.text,
        onSurfaceVariant: AppColors.quietText,
        outline: AppColors.outline,
        error: AppColors.danger,
      );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'Jersey10',
    textTheme: text,
    scaffoldBackgroundColor: AppColors.background,
    iconTheme: const IconThemeData(color: AppColors.text),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      scrolledUnderElevation: 0,
      centerTitle: true,
      toolbarHeight: 84,
      titleTextStyle: text.headlineMedium,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const PixelIcon('back'),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.card,
      indicatorColor: Colors.transparent,
      height: 72,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: _navColor(states)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelMedium!.copyWith(color: _navColor(states)),
      ),
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.card,
      shape: PixelBorder(side: BorderSide(width: 4, color: AppColors.outline)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 52),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.text,
        shape: shape,
        textStyle: text.labelLarge,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.emptyDay,
      selectedColor: AppColors.outline,
      side: BorderSide.none,
      shape: const PixelBorder(notch: 3),
      labelStyle: text.bodySmall,
      deleteIconColor: AppColors.quietText,
      showCheckmark: false,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.text,
      contentTextStyle: text.bodyMedium!.copyWith(color: AppColors.background),
      actionTextColor: AppColors.background,
      shape: shape,
      behavior: SnackBarBehavior.floating,
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: text.bodySmall!.copyWith(color: AppColors.background),
      decoration: const ShapeDecoration(color: AppColors.text, shape: shape),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      hintStyle: TextStyle(color: AppColors.quietText),
      labelStyle: TextStyle(color: AppColors.quietText),
      counterStyle: TextStyle(fontSize: 18, color: AppColors.quietText),
    ),
  );
}

Color _navColor(Set<WidgetState> states) =>
    states.contains(WidgetState.selected)
    ? AppColors.gold
    : AppColors.quietText;
