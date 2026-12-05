import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import '../widgets/entry_row.dart';
import '../widgets/entry_tile.dart';
import '../widgets/motion.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  var _month = DateTime(DateTime.now().year, DateTime.now().month);
  int? _categoryId;
  late var _entries = _watch();
  late final _categories = widget.db.select(widget.db.categories).watch();

  Stream<List<EntriesResult>> _watch() => widget.db
      .entries(
        isoDate(_month),
        isoDate(DateTime(_month.year, _month.month + 1, 0)),
        -1,
      )
      .watch();

  void _move(int step) => setState(() {
    _month = DateTime(_month.year, _month.month + step);
    _entries = _watch();
  });

  // 0 stands for "all" because a popup menu cannot return null.
  Widget _filter(
    String all,
    int? selected,
    Stream<List<(int, String)>> options,
    ValueChanged<int?> onSelected,
  ) => StreamBuilder(
    stream: options,
    builder: (context, snapshot) {
      final items = snapshot.data ?? [];
      return PopupMenuButton<int>(
        onSelected: (id) => setState(() => onSelected(id == 0 ? null : id)),
        itemBuilder: (_) => [
          PopupMenuItem(value: 0, child: Text(all)),
          for (final (id, name) in items)
            PopupMenuItem(value: id, child: Text(name)),
        ],
        child: Chip(
          label: Text(
            items.where((i) => i.$1 == selected).firstOrNull?.$2 ?? all,
          ),
          labelStyle: const TextStyle(color: ink),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    final now = DateTime.now();
    final current = !_month.isBefore(DateTime(now.year, now.month));
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PageTitle('Riwayat'),
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Bulan sebelumnya',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _move(-1),
            ),
            Expanded(
              child: Text(
                l10n.formatMonthYear(_month),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Bulan berikutnya',
              icon: const Icon(Icons.chevron_right),
              onPressed: current ? null : () => _move(1),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            _filter(
              'Semua kategori',
              _categoryId,
              _categories.map((l) => [for (final c in l) (c.id, c.name)]),
              (id) => _categoryId = id,
            ),
          ],
        ),
        Expanded(
          child: StreamBuilder(
            stream: _entries,
            builder: (context, snapshot) {
              final entries = [
                for (final e in snapshot.data ?? <EntriesResult>[])
                  if (_categoryId == null || e.categoryId == _categoryId) e,
              ];
              if (entries.isEmpty) {
                return const Center(child: Text('Tidak ada transaksi'));
              }
              final days = <String, List<EntriesResult>>{};
              final spent = <int, int>{};
              for (final e in entries) {
                days.putIfAbsent(e.date, () => []).add(e);
                if (e.type == 'expense') {
                  final day = DateTime.parse(e.date).day;
                  spent[day] = (spent[day] ?? 0) + e.amount;
                }
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
                children: [
                  if (spent.isNotEmpty)
                    Rise(0, child: _DailyChart(_month, spent)),
                  for (final MapEntry(key: date, value: list)
                      in days.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                      child: Text(
                        [
                          l10n.formatMediumDate(DateTime.parse(date)),
                          if (spent[DateTime.parse(date).day] case final out?)
                            '−${formatRupiah(out)}',
                        ].join(' · '),
                        style: const TextStyle(color: muted),
                      ),
                    ),
                    Rise(
                      1,
                      child: AppCard(
                        child: Column(
                          children: [
                            for (final e in list) EntryRow(widget.db, e),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DailyChart extends StatelessWidget {
  const _DailyChart(this.month, this.spent);

  final DateTime month;
  final Map<int, int> spent;

  @override
  Widget build(BuildContext context) {
    final length = DateUtils.getDaysInMonth(month.year, month.month);
    final top = spent.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Pengeluaran per hari', style: TextStyle(color: muted)),
          Text(
            'Tertinggi: tanggal ${top.key}, ${formatRupiah(top.value)}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
            child: AnimatedBuilder(
              animation: Entrance.of(context),
              builder: (context, _) {
                final grown = const Interval(
                  .2,
                  1,
                  curve: Curves.easeOutCubic,
                ).transform(Entrance.of(context).value);
                return BarChart(
                  duration: Duration.zero,
                  BarChartData(
                    maxY: top.value.toDouble(),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      topTitles: const AxisTitles(),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (x, meta) => x == 1 || x % 5 == 0
                              ? Text(
                                  '${x.toInt()}',
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 10,
                                  ),
                                )
                              : const SizedBox(),
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                          'Tanggal ${group.x}\n${formatRupiah(rod.toY.round())}',
                          const TextStyle(color: ink, fontSize: 12),
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var day = 1; day <= length; day++)
                        BarChartGroupData(
                          x: day,
                          barRods: [
                            BarChartRodData(
                              toY: (spent[day] ?? 0) * grown,
                              width: 6,
                              gradient: const LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [Color(0xFF2A6FC4), Color(0xFF6FB0FF)],
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(3),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
