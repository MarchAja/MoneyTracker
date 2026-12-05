import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import '../widgets/entry_tile.dart';
import '../widgets/motion.dart';

// Validated for this dark surface; slices are also named in the list below.
const _sliceColors = [
  Color(0xFF3987E5),
  Color(0xFF199E70),
  Color(0xFFC98500),
  Color(0xFF9085E9),
];
const _otherColor = Color(0xFF7C8B87);

class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  var _month = DateTime(DateTime.now().year, DateTime.now().month);
  late var _entries = _watch();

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

  Widget _total(String label, String value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = !_month.isBefore(DateTime(now.year, now.month));
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: PageTitle('Ringkasan'),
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
                MaterialLocalizations.of(context).formatMonthYear(_month),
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
        Expanded(
          child: StreamBuilder(
            stream: _entries,
            builder: (context, snapshot) {
              // transfers are neither income nor spending
              var income = 0, expense = 0;
              final byCategory = <int, (String, String?, int)>{};
              for (final e in snapshot.data ?? <EntriesResult>[]) {
                if (e.type == 'income') income += e.amount;
                if (e.type != 'expense') continue;
                expense += e.amount;
                final sum = byCategory[e.categoryId!]?.$3 ?? 0;
                byCategory[e.categoryId!] = (
                  e.categoryName!,
                  e.categoryIcon,
                  sum + e.amount,
                );
              }
              final categories = byCategory.values.toList()
                ..sort((a, b) => b.$3.compareTo(a.$3));
              final rest = categories
                  .skip(_sliceColors.length)
                  .fold(0, (a, c) => a + c.$3);
              Color colorOf(int i) =>
                  i < _sliceColors.length ? _sliceColors[i] : _otherColor;
              final net = income - expense;
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                children: [
                  Rise(
                    0,
                    child: AppCard(
                      child: Column(
                        children: [
                          _total(
                            'Pemasukan',
                            '${income > 0 ? '+' : ''}${formatRupiah(income)}',
                            incomeColor,
                          ),
                          _total(
                            'Pengeluaran',
                            formatRupiah(-expense),
                            expenseColor,
                          ),
                          _total(
                            'Selisih',
                            '${net > 0 ? '+' : ''}${formatRupiah(net)}',
                            ink,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (categories.isEmpty)
                    const AppCard(child: Text('Belum ada pengeluaran'))
                  else
                    Rise(
                      1,
                      child: AppCard(
                        child: Column(
                          children: [
                            const Text(
                              'Pengeluaran per kategori',
                              style: TextStyle(color: muted),
                            ),
                            const SizedBox(height: 12),
                            Semantics(
                              label: 'Diagram donat pengeluaran per kategori',
                              child: SizedBox(
                                height: 180,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    _Total(expense),
                                    RotationTransition(
                                      turns: Entrance.of(context).drive(
                                        Tween(begin: -.25, end: 0.0).chain(
                                          CurveTween(
                                            curve: Curves.easeOutCubic,
                                          ),
                                        ),
                                      ),
                                      child: PieChart(
                                        PieChartData(
                                          centerSpaceRadius: 56,
                                          sectionsSpace: 2,
                                          startDegreeOffset: -90,
                                          sections: [
                                            for (final (i, c)
                                                in categories
                                                    .take(_sliceColors.length)
                                                    .indexed)
                                              PieChartSectionData(
                                                value: c.$3.toDouble(),
                                                color: colorOf(i),
                                                radius: 28,
                                                showTitle: false,
                                              ),
                                            if (rest > 0)
                                              PieChartSectionData(
                                                value: rest.toDouble(),
                                                color: _otherColor,
                                                radius: 28,
                                                showTitle: false,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            for (final (i, (name, icon, amount))
                                in categories.indexed)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      color: colorOf(i),
                                    ),
                                    const SizedBox(width: 10),
                                    Icon(
                                      categoryIcons[icon] ?? Icons.more_horiz,
                                      color: muted,
                                    ),
                                  ],
                                ),
                                title: Text(name),
                                subtitle: Text(
                                  '${(amount * 100 / expense).round()}%',
                                ),
                                trailing: RowAmount(formatRupiah(amount)),
                              ),
                          ],
                        ),
                      ),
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

/// The short total in the middle of the donut.
class _Total extends StatelessWidget {
  const _Total(this.expense);

  final int expense;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 96,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        children: [
          const Text(
            'Pengeluaran',
            style: TextStyle(color: muted, fontSize: 11),
          ),
          Text(
            'Rp${NumberFormat.compact(locale: 'id').format(expense)}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );
}
