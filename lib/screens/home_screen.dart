import 'package:animations/animations.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_ui/material_ui.dart';

import '../capture/capture.dart';
import '../data/database.dart';
import '../theme.dart';
import '../util/device.dart';
import '../util/rupiah.dart';
import '../widgets/entry_row.dart';
import '../widgets/entry_tile.dart';
import '../widgets/motion.dart';
import 'bills_screen.dart';
import 'drafts_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'summary_screen.dart';

/// The four tabs.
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

  var _tab = 0;

  /// Pull to refresh: reads waiting notifications and the reader's status.
  Future<void> _refresh() async {
    await importNotifications(widget.db);
    captureRefresh.value++;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      // one swiped row at a time
      child: RefreshIndicator(
        color: accent,
        backgroundColor: tint,
        onRefresh: _refresh,
        child: SlidableAutoCloseBehavior(
          child: IndexedStack(
            index: _tab,
            children: [
              for (final (i, screen) in [
                _Dashboard(db: widget.db),
                HistoryScreen(db: widget.db),
                SummaryScreen(db: widget.db),
                SettingsScreen(db: widget.db),
              ].indexed)
                Entrance(
                  active: _tab == i,
                  child: _FadeThrough(child: screen),
                ),
            ],
          ),
        ),
      ),
    ),
    floatingActionButton: _tab >= 2 ? null : RecordButton(db: widget.db),
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 24,
            offset: Offset(0, -8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home, color: accent),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.format_list_bulleted),
              selectedIcon: Icon(Icons.view_list, color: accent),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.donut_large_outlined),
              selectedIcon: Icon(Icons.donut_large, color: accent),
              label: 'Ringkasan',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings, color: accent),
              label: 'Pengaturan',
            ),
          ],
        ),
      ),
    ),
  );
}

/// The tab's content fades and grows in as it is shown.
class _FadeThrough extends StatelessWidget {
  const _FadeThrough({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => FadeThroughTransition(
    // the first part of the tab's entrance animation
    animation: Entrance.of(context)
        .drive(CurveTween(curve: const Interval(0, .25))),
    secondaryAnimation: kAlwaysDismissedAnimation,
    // an opaque fill would hide the rows' touch ripples
    fillColor: Colors.transparent,
    child: child,
  );
}

class _Dashboard extends StatefulWidget {
  const _Dashboard({required this.db});

  final AppDatabase db;

  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  late final _totals = widget.db.totals().watchSingle();
  late final _recent = widget.db.entries('0000-01-01', '9999-12-31', 5).watch();
  late final _drafts = widget.db.pendingDrafts().watch();
  late final _bills = widget.db.billList().watch();

  Widget _total(String label, int amount, IconData icon, Color color) => Row(
    children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFF07231F),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: const TextStyle(color: Color(0xFFCDEEE6))),
            CountUp(
              amount,
              builder: (shown) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  color == incomeColor
                      ? '${shown > 0 ? '+' : ''}${formatRupiah(shown)}'
                      : formatRupiah(-shown),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 90),
      children: [
        Rise(
          0,
          child: AppCard(
            hero: true,
            child: StreamBuilder(
              stream: _totals,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Gagal membuka data: ${snapshot.error}');
                }
                return Column(
                  children: [
                    _total(
                      'Total pemasukan',
                      snapshot.data?.income ?? 0,
                      Icons.south,
                      incomeColor,
                    ),
                    const Divider(height: 28, color: Color(0xFF2F8A76)),
                    _total(
                      'Total pengeluaran',
                      snapshot.data?.expense ?? 0,
                      Icons.north,
                      expenseColor,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        StreamBuilder(
          stream: _drafts,
          builder: (context, snapshot) {
            final count = snapshot.data?.length ?? 0;
            if (count == 0) return const SizedBox();
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Pulse(
                child: Pressable(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: tint,
                      foregroundColor: accent,
                      side: const BorderSide(color: accent),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.notifications_outlined),
                    label: Text('$count transaksi perlu dikonfirmasi'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DraftsScreen(db: widget.db),
                      ),
                    ),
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
        Rise(
          1,
          child: AppCard(
            child: StreamBuilder(
              stream: _bills,
              builder: (context, snapshot) {
                final owed = (snapshot.data ?? [])
                    .where((b) => b.kind == 'split')
                    .fold(0, (sum, b) => sum + b.unpaid);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const IconBadge(Icons.groups_outlined),
                  title: const Text('Patungan & split bill'),
                  subtitle: owed == 0
                      ? null
                      : Text('Belum dibayar teman: ${formatRupiah(owed)}'),
                  trailing: const Icon(Icons.chevron_right, color: muted),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BillsScreen(db: widget.db),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const Rise(1, child: SectionTitle('Terakhir')),
        Rise(
          2,
          child: AppCard(
            child: StreamBuilder(
              stream: _recent,
              builder: (context, snapshot) {
                final entries = snapshot.data ?? [];
                if (entries.isEmpty) return const Text('Belum ada transaksi');
                return Column(
                  children: [for (final e in entries) EntryRow(widget.db, e)],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
