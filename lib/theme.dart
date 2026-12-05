import 'package:animations/animations.dart';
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

const _raised = Color(0xFF1D2D2A);

ButtonStyle _gradientStyle({
  required List<Color> colors,
  required Color border,
  required Color foreground,
  required double radius,
  required Color glow,
}) => ButtonStyle(
  foregroundColor: WidgetStatePropertyAll(foreground),
  backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
  shadowColor: WidgetStatePropertyAll(glow),
  elevation: const WidgetStatePropertyAll(6),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
  ),
  // Ink, so the touch ripple is drawn on top of the gradient
  backgroundBuilder: (context, states, child) => Ink(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ),
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(radius),
    ),
    child: child,
  ),
);

/// The glowing main action.
final primaryStyle = _gradientStyle(
  colors: const [Color(0xFF6EE7CB), Color(0xFF35C3A4)],
  border: const Color(0xFF7FF0D6),
  foreground: onAccent,
  radius: 14,
  glow: const Color(0xFF35C3A4),
);

/// Keys and tiles that look pressable.
ButtonStyle raisedStyle({bool selected = false}) => _gradientStyle(
  colors: selected
      ? const [tint, tint]
      : const [Color(0xFF223430), Color(0xFF182623)],
  border: selected ? accent : line,
  foreground: ink,
  radius: 14,
  glow: Colors.black,
);

/// A heading above a card.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    child: Text(
      text,
      style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
    ),
  );
}

/// The title at the top of a tab.
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
    ),
  );
}

final appTheme = ThemeData(
  fontFamily: 'PlusJakartaSans',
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
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {
      TargetPlatform.android: SharedAxisPageTransitionsBuilder(
        transitionType: SharedAxisTransitionType.horizontal,
        fillColor: background,
      ),
    },
  ),
  chipTheme: ChipThemeData(
    backgroundColor: _raised,
    elevation: 3,
    shadowColor: Colors.black,
    side: const BorderSide(color: line),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  ),
  segmentedButtonTheme: SegmentedButtonThemeData(
    style: ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? accent : _raised,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? onAccent : ink,
      ),
      side: const WidgetStatePropertyAll(BorderSide(color: line)),
    ),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (s) =>
          s.contains(WidgetState.selected) ? onAccent : const Color(0xFFC7D8D4),
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? const Color(0xFF35C3A4) : line,
    ),
  ),
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: Color(0xFF121C1A),
    indicatorColor: tint,
  ),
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
      boxShadow: [
        BoxShadow(
          // the main card glows in its own color
          color: hero ? const Color(0x730D5A4A) : const Color(0x73000000),
          blurRadius: hero ? 32 : 24,
          offset: Offset(0, hero ? 16 : 10),
        ),
      ],
    ),
    child: child,
  );
}
