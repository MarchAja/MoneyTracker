import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../widgets/data_card.dart';

class FirstWalletScreen extends StatefulWidget {
  const FirstWalletScreen({super.key, required this.db});

  final AppDatabase db;

  @override
  State<FirstWalletScreen> createState() => _FirstWalletScreenState();
}

class _FirstWalletScreenState extends State<FirstWalletScreen> {
  final _name = TextEditingController(text: 'Tunai');
  final _balance = TextEditingController();
  var _kind = 'cash';
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);
    await widget.db
        .into(widget.db.wallets)
        .insert(
          WalletsCompanion.insert(
            name: name,
            kind: _kind,
            initialBalance: Value(int.tryParse(_balance.text) ?? 0),
          ),
        );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Buat dompet pertama',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Nama dompet',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton(
            segments: const [
              ButtonSegment(value: 'cash', label: Text('Tunai')),
              ButtonSegment(value: 'bank', label: Text('Bank')),
              ButtonSegment(value: 'ewallet', label: Text('E-wallet')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _balance,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12),
            ],
            decoration: const InputDecoration(
              labelText: 'Saldo awal',
              prefixText: 'Rp ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Mulai'),
          ),
          TextButton(
            onPressed: () => restoreFlow(context, widget.db),
            child: const Text('Pulihkan dari backup'),
          ),
        ],
      ),
    ),
  );
}
