import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';
import '../theme.dart';
import '../util/backup.dart';
import '../util/device.dart';
import 'entry_tile.dart';

void _say(ScaffoldMessengerState messenger, String text) {
  messenger.removeCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String text,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Returns true when the file was written.
Future<bool> _save(
  BuildContext context,
  String kind,
  String extension,
  Future<String> Function() content,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await _confirm(
    context,
    'Berkas tidak terenkripsi',
    'Siapa pun yang membuka berkas ini bisa membaca catatan keuanganmu. '
        'Simpan di tempat yang aman.',
    'Simpan',
  );
  if (!ok) return false;
  try {
    final date = isoDate(DateTime.now());
    final saved = await FilePicker.saveFile(
      fileName: 'moneytracker-$date.$extension',
      bytes: utf8.encode(await content()),
      mimeType: kind,
    );
    if (saved == null) return false;
    _say(messenger, 'Berkas disimpan');
    return true;
  } on Exception catch (e) {
    _say(messenger, 'Gagal menyimpan: $e');
    return false;
  }
}

/// Pick, validate, confirm, keep a copy, replace.
Future<void> _restore(BuildContext context, AppDatabase db) async {
  // held now: the screen can be left while this runs
  final messenger = ScaffoldMessenger.of(context);
  try {
    final file = await FilePicker.pickFile();
    if (file == null) return;
    final backup = parseBackup(utf8.decode(await file.readAsBytes()));
    if (!context.mounted) return;
    final ok = await _confirm(
      context,
      'Pulihkan data?',
      'Berkas berisi ${backup.categories.length} kategori, '
          '${backup.entries.length} transaksi, dan '
          '${backup.bills.length} patungan.\n\n'
          'Semua data di aplikasi saat ini akan diganti.',
      'Ganti data',
    );
    if (!ok) return;
    final previous = await backupJson(db);
    final dir = await getApplicationDocumentsDirectory();
    await File('${dir.path}/sebelum-pulihkan.json').writeAsString(previous);
    final hadData =
        (await db.select(db.transactions).get()).isNotEmpty ||
        (await db.select(db.bills).get()).isNotEmpty;
    await restoreBackup(db, backup);
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: const Text('Data dipulihkan'),
        persist: false,
        action: hadData
            ? SnackBarAction(
                label: 'Urungkan',
                onPressed: () => restoreBackup(db, parseBackup(previous)),
              )
            : null,
      ),
    );
  } on FormatException catch (e) {
    _say(messenger, e.message);
  } on Exception {
    // a constraint failed: the transaction was rolled back
    _say(messenger, 'Gagal memulihkan. Data lama tidak berubah.');
  }
}

/// The "Data" section of Pengaturan.
class DataCard extends StatelessWidget {
  const DataCard({super.key, required this.db});

  final AppDatabase db;

  Widget _row(IconData icon, String label, VoidCallback onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: IconBadge(icon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right, color: muted),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      children: [
        _row(Icons.save_outlined, 'Backup data', () async {
          final saved = await _save(
            context,
            'application/json',
            'json',
            () => backupJson(db),
          );
          if (saved) {
            await setPref('lastBackup', DateTime.now().toIso8601String());
          }
        }),
        _row(
          Icons.restore,
          'Pulihkan dari backup',
          () => _restore(context, db),
        ),
        _row(
          Icons.table_chart_outlined,
          'Ekspor CSV',
          () => _save(context, 'text/csv', 'csv', () => exportCsv(db)),
        ),
      ],
    ),
  );
}
