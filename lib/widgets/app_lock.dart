import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/device.dart';
import 'entry_tile.dart';

/// How long the app may sit in the background before it locks again.
const _grace = Duration(seconds: 30);

/// False when cancelled or failed; null when the phone has no screen lock.
Future<bool?> authenticate(String reason) async {
  final auth = LocalAuthentication();
  try {
    if (!await auth.isDeviceSupported()) return null;
    return await auth.authenticate(localizedReason: reason);
  } on LocalAuthException catch (e) {
    return e.code == LocalAuthExceptionCode.noCredentialsSet ? null : false;
  } on PlatformException {
    return false;
  }
}

/// Covers the whole app while locked. The app underneath keeps its state.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.locked, required this.child});

  /// Whether the lock is on at start, read before the first frame.
  final bool locked;
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool _locked = widget.locked;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    // the system PIN screen also pauses us: ignore that while already locked
    if (state == AppLifecycleState.paused && !_locked) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left == null || DateTime.now().difference(left) < _grace) return;
      if (await getPref('lock') == 'on' && mounted) {
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() => _locked = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Offstage(offstage: _locked, child: widget.child),
      if (_locked) _LockScreen(onUnlock: () => setState(() => _locked = false)),
    ],
  );
}

class _LockScreen extends StatefulWidget {
  const _LockScreen({required this.onUnlock});

  final VoidCallback onUnlock;

  @override
  State<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<_LockScreen> {
  @override
  void initState() {
    super.initState();
    _unlock();
  }

  Future<void> _unlock() async {
    // no screen lock on the phone any more: do not shut the owner out
    if (await authenticate('Buka MoneyTracker') == false || !mounted) return;
    widget.onUnlock();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, size: 48, color: accent),
          const SizedBox(height: 12),
          const Text('MoneyTracker terkunci'),
          const SizedBox(height: 20),
          FilledButton(
            style: primaryStyle,
            onPressed: _unlock,
            child: const Text('Buka'),
          ),
        ],
      ),
    ),
  );
}

/// The lock switch in Pengaturan. Changing it needs the owner's authentication.
class LockCard extends StatefulWidget {
  const LockCard({super.key});

  @override
  State<LockCard> createState() => _LockCardState();
}

class _LockCardState extends State<LockCard> {
  var _on = false;

  @override
  void initState() {
    super.initState();
    getPref('lock').then((value) {
      if (mounted) setState(() => _on = value == 'on');
    });
  }

  Future<void> _toggle(bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await authenticate(
      on ? 'Aktifkan kunci aplikasi' : 'Matikan kunci aplikasi',
    );
    if (ok == false) return;
    if (ok == null && on) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Pasang kunci layar di ponsel terlebih dahulu.'),
        ),
      );
      return;
    }
    await setPref('lock', on ? 'on' : null);
    await setSecureScreen(on);
    if (mounted) setState(() => _on = on);
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: const IconBadge(Icons.lock_outline),
      title: const Text('Kunci aplikasi'),
      subtitle: const Text('Sidik jari atau PIN ponsel'),
      value: _on,
      onChanged: _toggle,
    ),
  );
}
