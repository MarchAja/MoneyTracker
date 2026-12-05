import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'screens/home_screen.dart';
import 'theme.dart';
import 'util/device.dart';
import 'widgets/app_lock.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final locked = await getPref('lock') == 'on';
  runApp(MoneyTrackerApp(db: AppDatabase(), locked: locked));
}

class MoneyTrackerApp extends StatelessWidget {
  const MoneyTrackerApp({super.key, required this.db, this.locked = false});

  final AppDatabase db;
  final bool locked;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MoneyTracker',
    debugShowCheckedModeBanner: false,
    theme: appTheme,
    // Android's default stretches the whole page when scrolled past the end
    scrollBehavior: const MaterialScrollBehavior().copyWith(overscroll: false),
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => LockGate(locked: locked, child: child!),
    home: HomeScreen(db: db),
  );
}
