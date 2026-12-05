import 'package:material_ui/material_ui.dart';

import '../capture/capture.dart';
import '../data/database.dart';
import '../theme.dart';
import '../util/device.dart';
import '../util/rupiah.dart';
import '../widgets/entry_tile.dart';
import 'drafts_screen.dart';
import 'first_wallet_screen.dart';
import 'history_screen.dart';
import 'record_screen.dart';
import 'settings_screen.dart';
import 'summary_screen.dart';

/// First-wallet setup, then the tabs.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    importNotifications(widget.db);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) importNotifications(widget.db);
  }

  late final _wallets = widget.db.walletBalances().watch();
  var _tab = 0;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _wallets,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(child: Text('Gagal membuka data: ${snapshot.error}')),
        );
      }
      final wallets = snapshot.data;
      if (wallets == null) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (wallets.isEmpty) return FirstWalletScreen(db: widget.db);
      return Scaffold(
        body: SafeArea(
          child: IndexedStack(
            index: _tab,
            children: [
              _Dashboard(db: widget.db, wallets: wallets),
              HistoryScreen(db: widget.db),
              SummaryScreen(db: widget.db),
              SettingsScreen(db: widget.db),
            ],
          ),
        ),
        floatingActionButton: _tab >= 2
            ? null
            : FloatingActionButton.extended(
                onPressed: () => openRecord(context, widget.db),
                label: const Text('+ Catat'),
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.format_list_bulleted),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.donut_large_outlined),
              label: 'Ringkasan',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              label: 'Pengaturan',
            ),
          ],
        ),
      );
    },
  );
}

class _Dashboard extends StatefulWidget {
  const _Dashboard({required this.db, required this.wallets});

  final AppDatabase db;
  final List<WalletBalancesResult> wallets;

  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  // shortcut: "this month" is fixed when the app starts; refresh on resume if
  // people leave it open across a month boundary.
  final _now = DateTime.now();
  late final _month = widget.db
      .entries(
        isoDate(DateTime(_now.year, _now.month)),
        isoDate(DateTime(_now.year, _now.month + 1, 0)),
        -1,
      )
      .watch();
  late final _recent = widget.db.entries('0000-01-01', '9999-12-31', 5).watch();
  late final _kinds = widget.db.select(widget.db.wallets).watch();
  late final _drafts = widget.db.pendingDrafts().watch();

  Widget _flow(String label, int amount, Color color) => Expanded(
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: muted, fontSize: 12)),
          FittedBox(
            child: Text(
              '${color == incomeColor ? '+' : '−'}${formatRupiah(amount)}',
              style: TextStyle(
                color: color,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  // Beranda is rebuilt with every tab switch, so a new backup clears the note.
  Future<bool> _backupDue() async {
    final first = await widget.db
        .customSelect('SELECT MIN(created_at) AS t FROM transactions')
        .map((row) => row.readNullable<int>('t'))
        .getSingle();
    if (first == null) return false;
    final last = DateTime.tryParse(await getPref('lastBackup') ?? '');
    final since = last ?? DateTime.fromMillisecondsSinceEpoch(first * 1000);
    return DateTime.now().difference(since).inDays > 30;
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.wallets.fold(0, (sum, w) => sum + w.balance);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 90),
      children: [
        AppCard(
          hero: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Total saldo'),
              FittedBox(
                child: Text(
                  formatRupiah(total),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        StreamBuilder(
          stream: _drafts,
          builder: (context, snapshot) {
            final count = snapshot.data?.length ?? 0;
            if (count == 0) return const SizedBox();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: const Icon(Icons.notifications_outlined),
                label: Text('$count transaksi perlu dikonfirmasi'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DraftsScreen(db: widget.db),
                  ),
                ),
              ),
            );
          },
        ),
        FutureBuilder(
          future: _backupDue(),
          builder: (context, snapshot) => snapshot.data == true
              ? const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: AppCard(
                    child: Text(
                      'Sudah lebih dari 30 hari belum backup. '
                      'Buka Pengaturan > Backup data.',
                    ),
                  ),
                )
              : const SizedBox(),
        ),
        const SizedBox(height: 12),
        StreamBuilder(
          stream: _month,
          builder: (context, snapshot) {
            int sum(String type) => (snapshot.data ?? [])
                .where((e) => e.type == type)
                .fold(0, (a, e) => a + e.amount);
            return Row(
              children: [
                _flow('Masuk bulan ini', sum('income'), incomeColor),
                const SizedBox(width: 10),
                _flow('Keluar bulan ini', sum('expense'), expenseColor),
              ],
            );
          },
        ),
        const _Heading('Dompet'),
        AppCard(
          child: StreamBuilder(
            stream: _kinds,
            builder: (context, snapshot) {
              final kinds = {
                for (final w in snapshot.data ?? <Wallet>[]) w.id: w.kind,
              };
              return Column(
                children: [
                  // an archived wallet stays visible while it still holds money
                  for (final w in widget.wallets)
                    if (!w.archived || w.balance != 0)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: IconBadge(
                          walletIcons[kinds[w.id]] ??
                              Icons.account_balance_wallet_outlined,
                        ),
                        title: Text(w.archived ? '${w.name} (arsip)' : w.name),
                        trailing: Text(
                          formatRupiah(w.balance),
                          style: const TextStyle(
                            fontSize: 14,
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
        const _Heading('Terakhir'),
        AppCard(
          child: StreamBuilder(
            stream: _recent,
            builder: (context, snapshot) {
              final entries = snapshot.data ?? [];
              if (entries.isEmpty) return const Text('Belum ada transaksi');
              return Column(
                children: [
                  for (final e in entries)
                    EntryTile(
                      e,
                      onTap: () => openRecord(context, widget.db, editId: e.id),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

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
