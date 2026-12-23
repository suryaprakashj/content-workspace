import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_services.dart';
import '../services/settings_service.dart';

/// Covers the app with a lock screen when app lock is on: at start-up and
/// when returning after more than 30 seconds away.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  static const _graceAway = Duration(seconds: 30);

  late bool _locked;
  bool _authenticating = false;
  DateTime? _wentAway;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _locked = context.read<SettingsService>().lockEnabled;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_locked) {
        _unlock();
      } else {
        _afterUnlock();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final settings = context.read<SettingsService>();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      // The system unlock prompt itself pauses the app; ignore that.
      if (!_authenticating) _wentAway ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final away = _wentAway;
      _wentAway = null;
      if (settings.lockEnabled && !_locked && away != null && DateTime.now().difference(away) > _graceAway) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_authenticating) return;
    _authenticating = true;
    final services = context.read<AppServices>();
    final ok = await services.lock.authenticate();
    _authenticating = false;
    if (!mounted) return;
    if (ok) {
      setState(() => _locked = false);
      _afterUnlock();
    }
  }

  void _afterUnlock() {
    // Daily automatic Drive backup, if turned on.
    context.read<AppServices>().maybeAutoBackup();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Keep the app (and its navigation state) alive under the lock.
        TickerMode(enabled: !_locked, child: ExcludeSemantics(excluding: _locked, child: widget.child)),
        if (_locked) Positioned.fill(child: _LockScreen(onUnlock: _unlock)),
      ],
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.onUnlock});
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                    child: Icon(Icons.lock_outline, size: 34, color: scheme.onPrimaryContainer),
                  ),
                  const SizedBox(height: 20),
                  Text('Content Workspace is locked',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text('Use your fingerprint, face or phone PIN to open it.',
                      textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(200, 50)),
                    onPressed: onUnlock,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Unlock'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
