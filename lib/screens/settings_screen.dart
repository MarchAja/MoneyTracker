import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../theme.dart';
import '../util/device.dart';
import '../widgets/app_lock.dart';
import '../widgets/capture_card.dart';
import '../widgets/data_card.dart';
import '../widgets/entry_tile.dart';
import 'categories_screen.dart';
import 'wallets_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.db});

  final AppDatabase db;

  Widget _row(BuildContext context, IconData icon, String label, Widget page) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: IconBadge(icon),
        title: Text(label),
        trailing: const Icon(Icons.chevron_right, color: muted),
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => page)),
      );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text('Pengaturan', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      AppCard(
        child: Column(
          children: [
            _row(
              context,
              Icons.account_balance_wallet_outlined,
              'Dompet',
              WalletsScreen(db: db),
            ),
            _row(
              context,
              Icons.sell_outlined,
              'Kategori',
              CategoriesScreen(db: db),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      CaptureCard(db: db),
      const SizedBox(height: 14),
      const LockCard(),
      const SizedBox(height: 14),
      DataCard(db: db),
      const SizedBox(height: 32),
      const Text(
        'MoneyTracker\n© 2026 MarchAja',
        textAlign: TextAlign.center,
        style: TextStyle(color: muted),
      ),
      TextButton(
        onPressed: () => openUrl('https://github.com/MarchAja'),
        child: const Text('github.com/MarchAja'),
      ),
    ],
  );
}
