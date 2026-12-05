import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../capture/capture.dart';
import '../data/database.dart';
import '../theme.dart';

// Only used to put likely apps first; the user decides what is read.
final _likely = RegExp(
  r'bca|seabank|jago|gojek|gopay|shopee|\bdana\b|\bblu\b|\bovo\b',
  caseSensitive: false,
);

class CaptureAppsScreen extends StatefulWidget {
  const CaptureAppsScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<CaptureAppsScreen> createState() => _CaptureAppsScreenState();
}

class _CaptureAppsScreenState extends State<CaptureAppsScreen> {
  List<({String package, String label})>? _apps;
  List<Wallet> _wallets = [];
  Map<String, int> _selected = {};
  var _all = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final wallets = await (widget.db.select(
      widget.db.wallets,
    )..where((w) => w.archived.equals(false))).get();
    final status = await captureStatus();
    final apps = [
      ...await installedApps(),
      // lets a developer send test notifications with `adb shell cmd notification`
      if (kDebugMode)
        (package: 'com.android.shell', label: 'Notifikasi uji (adb)'),
    ]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    if (!mounted) return;
    setState(() {
      _wallets = wallets;
      _apps = apps;
      _selected = {...status.apps};
    });
  }

  void _set(String package, int? wallet) {
    setState(() {
      if (wallet == null) {
        _selected.remove(package);
      } else {
        _selected[package] = wallet;
      }
    });
    setCaptureApps(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final a in _apps ?? <({String package, String label})>[])
        if (_all ||
            _selected.containsKey(a.package) ||
            a.package == 'com.android.shell' ||
            _likely.hasMatch('${a.label} ${a.package}'))
          a,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aplikasi yang dibaca'),
        backgroundColor: background,
      ),
      body: _apps == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                for (final a in shown) ...[
                  SwitchListTile(
                    title: Text(a.label),
                    subtitle: Text(a.package),
                    value: _selected.containsKey(a.package),
                    onChanged: _wallets.isEmpty
                        ? null
                        : (on) =>
                              _set(a.package, on ? _wallets.first.id : null),
                  ),
                  if (_selected[a.package] case final selected?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DropdownButtonFormField(
                        key: ValueKey('${a.package}-$selected'),
                        initialValue: _wallets.any((w) => w.id == selected)
                            ? selected
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Masuk ke dompet',
                        ),
                        items: [
                          for (final w in _wallets)
                            DropdownMenuItem(value: w.id, child: Text(w.name)),
                        ],
                        onChanged: (id) => _set(a.package, id),
                      ),
                    ),
                ],
                if (!_all)
                  TextButton(
                    onPressed: () => setState(() => _all = true),
                    child: const Text('Tampilkan semua aplikasi'),
                  ),
              ],
            ),
    );
  }
}
