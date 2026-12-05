import 'package:material_ui/material_ui.dart';

import '../capture/capture.dart';
import '../capture/parser.dart';
import '../screens/capture_apps_screen.dart';
import '../theme.dart';
import '../util/rupiah.dart';
import 'entry_tile.dart';

/// The "Notifikasi" section of Pengaturan.
class CaptureCard extends StatefulWidget {
  const CaptureCard({super.key});

  @override
  State<CaptureCard> createState() => _CaptureCardState();
}

class _CaptureCardState extends State<CaptureCard> with WidgetsBindingObserver {
  var _status = const CaptureStatus();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    captureRefresh.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    captureRefresh.removeListener(_refresh);
    super.dispose();
  }

  // access is granted in Android's settings, so re-read on the way back
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final status = await captureStatus();
      if (mounted) setState(() => _status = status);
    } on Exception {
      // no native side (tests): stays off
    }
  }

  Future<void> _toggle(bool on) async {
    await setCaptureEnabled(on);
    await _refresh();
    if (!on || _status.access || !mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Izinkan akses notifikasi'),
        content: const Text(
          'Android akan memberi akses ke semua notifikasi. MoneyTracker hanya '
          'memproses aplikasi yang kamu pilih, di ponsel ini saja.\n\n'
          'Jika sakelarnya abu-abu, buka Info aplikasi MoneyTracker lalu pilih '
          '"Izinkan setelan terbatas".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buka pengaturan'),
          ),
        ],
      ),
    );
    if (open == true) await openAccessSettings();
  }

  String _lastRead(BuildContext context) {
    final last = _status.last;
    if (last == null) {
      return 'Belum ada notifikasi yang diterima dari aplikasi pilihan.';
    }
    final l10n = MaterialLocalizations.of(context);
    final parsed = parseNotification(last.title, last.text);
    final result = parsed == null
        ? 'tidak dikenali sebagai transaksi'
        : '${formatRupiah(parsed.amount)}, ${switch (parsed.type) {
            'income' => 'pemasukan',
            'expense' => 'pengeluaran',
            _ => 'arah belum jelas',
          }}';
    return '${l10n.formatShortMonthDay(last.time)} '
        '${l10n.formatTimeOfDay(TimeOfDay.fromDateTime(last.time))}\n'
        '${last.title}\n${last.text}\nHasil: $result';
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const IconBadge(Icons.notifications_outlined),
          title: const Text('Baca notifikasi'),
          subtitle: Text(
            !_status.enabled
                ? 'Mati'
                : _status.access
                ? 'Aktif'
                : 'Belum diberi akses di Android',
          ),
          value: _status.enabled,
          onChanged: _toggle,
        ),
        if (_status.enabled && !_status.access)
          TextButton(
            onPressed: openAccessSettings,
            child: const Text('Buka pengaturan akses'),
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const IconBadge(Icons.apps),
          title: const Text('Aplikasi yang dibaca'),
          subtitle: Text('${_status.apps.length} dipilih'),
          trailing: const Icon(Icons.chevron_right, color: muted),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CaptureAppsScreen(),
              ),
            );
            await _refresh();
          },
        ),
        if (_status.enabled)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Notifikasi terakhir terbaca'),
            subtitle: Text(_lastRead(context)),
          ),
      ],
    ),
  );
}
