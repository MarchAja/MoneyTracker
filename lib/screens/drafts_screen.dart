import 'package:material_ui/material_ui.dart';

import '../capture/capture.dart';
import '../data/database.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import 'record_screen.dart';

class DraftsScreen extends StatefulWidget {
  const DraftsScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends State<DraftsScreen> {
  late final _drafts = widget.db.pendingDrafts().watch();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Perlu dikonfirmasi'),
      backgroundColor: background,
    ),
    body: StreamBuilder(
      stream: _drafts,
      builder: (context, snapshot) {
        final drafts = snapshot.data ?? [];
        final l10n = MaterialLocalizations.of(context);
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              drafts.isEmpty
                  ? 'Tidak ada draf.'
                  : 'Dibaca dari notifikasi. Belum ikut dihitung.',
              style: const TextStyle(color: muted),
            ),
            for (final d in drafts)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${switch (d.type) {
                          'income' => '+',
                          'expense' => '−',
                          _ => 'Arah belum jelas · ',
                        }}${formatRupiah(d.amount)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: switch (d.type) {
                            'income' => incomeColor,
                            'expense' => expenseColor,
                            _ => ink,
                          },
                        ),
                      ),
                      Text(
                        l10n.formatMediumDate(
                          DateTime.fromMillisecondsSinceEpoch(
                            d.postedAt * 1000,
                          ),
                        ),
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Text(d.rawText ?? ''),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              style: raisedStyle(),
                              onPressed: () =>
                                  closeDraft(widget.db, d.id, 'rejected'),
                              child: const Text('Tolak'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              style: primaryStyle,
                              onPressed: () =>
                                  openRecord(context, widget.db, draft: d),
                              child: const Text('Periksa'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
