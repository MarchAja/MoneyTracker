import 'package:material_ui/material_ui.dart';

// Colors from the approved mockup.
const accent = Color(0xFF4FD8BA);
const onAccent = Color(0xFF04211B);
const background = Color(0xFF0A1110);
const ink = Color(0xFFEEF6F4);
const muted = Color(0xFF9DB2AD);
const line = Color(0xFF2A3B37);
const tint = Color(0xFF17322C);
const incomeColor = Color(0xFF8FB6FF);
const expenseColor = Color(0xFFFFA471);

final appTheme = ThemeData(
  colorScheme: const ColorScheme.dark(
    primary: accent,
    onPrimary: onAccent,
    secondaryContainer: tint,
    onSecondaryContainer: accent,
    surface: background,
    onSurface: ink,
    onSurfaceVariant: muted,
    surfaceContainer: Color(0xFF17221F),
    outline: Color(0xFF5D7A73),
    outlineVariant: line,
    error: expenseColor,
  ),
  scaffoldBackgroundColor: background,
);

/// Raised card with the mockup's gradient and shadow.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.hero = false});

  final Widget child;
  final bool hero;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: hero
            ? const [Color(0xFF146B5A), Color(0xFF0C3B36)]
            : const [Color(0xFF1B2927), Color(0xFF141F1D)],
      ),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: hero ? const Color(0xFF2F8A76) : line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x73000000),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: child,
  );
}
