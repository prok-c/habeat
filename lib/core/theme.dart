import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const background = Color(0xFF111010);
  static const card = Color(0xFF1A1818);
  static const emptyDay = Color(0xFF2B2B2B);
  static const outline = Color(0xFF3D3A3A);
  static const quietText = Color(0xFFA8A4A4);
  static const create = Color(0xFF66D506);
  static const danger = Color(0xFFFF5A5A);
}

Color hexColor(String hex) => Color(0xFF000000 | int.parse(hex, radix: 16));

ThemeData buildTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.create,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.create,
        onPrimary: Colors.black,
        surface: AppColors.background,
        onSurface: Colors.white,
        error: AppColors.danger,
      );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: AppColors.background,
      indicatorColor: AppColors.emptyDay,
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.card),
  );
}

/// The rounded dark panel used for every row and box in the design.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding:
            padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: child,
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
    child: Semantics(
      header: true,
      child: Text(text, style: const TextStyle(color: AppColors.quietText)),
    ),
  );
}
