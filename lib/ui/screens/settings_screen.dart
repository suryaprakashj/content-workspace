import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../services/app_services.dart';
import '../../services/backup_service.dart';
import '../../services/drive_service.dart';
import '../../services/settings_service.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ResponsiveScrollPage(
        maxWidth: 760,
        children: [
          const _GroupLabel('Appearance'),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                      ButtonSegment(value: true, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
                    ],
                    selected: {settings.isDark},
                    onSelectionChanged: (v) => settings.setDark(v.first),
                  ),
                ),
              ],
            ),
          ),
          const _GroupLabel('Security'),
          const _LockPanel(),
          const _BackupPasswordPanel(),
          const _GroupLabel('Google Drive backup'),
          const _DrivePanel(),
          const _GroupLabel('Backup file on this phone'),
          const _LocalBackupPanel(),
          const _GroupLabel('About'),
          const _AboutPanel(),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: mutedColor(context))),
      );
}

// ---------------------------------------------------------------- helpers

/// Runs [task] behind a blocking progress dialog. Returns false on error
/// (after showing it).
Future<bool> runWithProgress(BuildContext context, String message, Future<void> Function() task) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: 16),
          Expanded(child: Text(message)),
        ]),
      ),
    ),
  );
  final nav = Navigator.of(context, rootNavigator: true);
  try {
    await task();
    nav.pop();
    return true;
  } catch (e) {
    nav.pop();
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Something went wrong'),
          content: Text('$e'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    }
    return false;
  }
}

/// Asks for a new backup password twice. Returns it, or null.
Future<String?> askNewPassword(BuildContext context) async {
  final first = await textInputDialog(context,
      title: 'Set backup password', label: 'Password (min. 6 characters)', obscure: true, confirmLabel: 'Next');
  if (first == null || !context.mounted) return null;
  if (first.length < 6) {
    showSnack(context, 'Use at least 6 characters.');
    return null;
  }
  final second =
      await textInputDialog(context, title: 'Repeat password', label: 'Password', obscure: true, confirmLabel: 'Save');
  if (second == null || !context.mounted) return null;
  if (first != second) {
    showSnack(context, 'The passwords did not match.');
    return null;
  }
  return first;
}

/// Restores [bytes], trying the saved password first, then asking.
Future<void> restoreFlow(BuildContext context, Uint8List bytes) async {
  final services = context.read<AppServices>();
  final ok = await confirmDialog(
    context,
    title: 'Restore this backup?',
    message: 'Everything currently in the app will be replaced by the backup.',
    confirmLabel: 'Restore',
  );
  if (!ok || !context.mounted) return;

  final saved = await services.settings.backupPassword();
  if (!context.mounted) return;
  if (saved != null && saved.isNotEmpty) {
    try {
      await runWithProgressOrThrow(context, 'Restoring…', () => services.backup.restoreBackup(bytes, saved));
      if (context.mounted) showSnack(context, 'Backup restored');
      return;
    } on BackupException catch (e) {
      if (!e.message.startsWith('Wrong backup password')) {
        if (context.mounted) showSnack(context, e.message);
        return;
      }
    }
  }
  if (!context.mounted) return;
  final pw = await textInputDialog(context,
      title: 'Backup password', label: 'Password used for this backup', obscure: true, confirmLabel: 'Restore');
  if (pw == null || !context.mounted) return;
  final done = await runWithProgress(context, 'Restoring…', () => services.backup.restoreBackup(bytes, pw));
  if (done && context.mounted) showSnack(context, 'Backup restored');
}

/// Like [runWithProgress] but lets the error escape to the caller.
Future<void> runWithProgressOrThrow(BuildContext context, String message, Future<void> Function() task) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: 16),
          Expanded(child: Text(message)),
        ]),
      ),
    ),
  );
  final nav = Navigator.of(context, rootNavigator: true);
  try {
    await task();
  } finally {
    nav.pop();
  }
}

// ---------------------------------------------------------------- panels

class _LockPanel extends StatelessWidget {
  const _LockPanel();

  Future<void> _toggle(BuildContext context, bool on) async {
    final services = context.read<AppServices>();
    if (on) {
      if (!await services.lock.isAvailable()) {
        if (context.mounted) showSnack(context, 'Set up a screen lock or fingerprint on your phone first.');
        return;
      }
      final ok = await services.lock.authenticate(reason: 'Confirm to turn on app lock');
      if (!ok) return;
    }
    await services.settings.setLockEnabled(on);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    return Card(
      child: SwitchListTile(
        secondary: const Icon(Icons.fingerprint),
        title: const Text('App lock'),
        subtitle: const Text('Fingerprint, face or phone PIN when opening the app'),
        value: settings.lockEnabled,
        onChanged: (v) => _toggle(context, v),
      ),
    );
  }
}

class _BackupPasswordPanel extends StatelessWidget {
  const _BackupPasswordPanel();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    return FutureBuilder<bool>(
      future: settings.hasBackupPassword(),
      builder: (context, snap) {
        final has = snap.data ?? false;
        return Card(
          child: ListTile(
            leading: const Icon(Icons.password),
            title: const Text('Backup password'),
            subtitle: Text(has
                ? 'Set. Every backup is encrypted with it. You need it to restore on a new phone, so keep it safe.'
                : 'Not set. Needed before you can make backups.'),
            trailing: TextButton(
              onPressed: () async {
                final pw = await askNewPassword(context);
                if (pw == null) return;
                await settings.setBackupPassword(pw);
                if (context.mounted) showSnack(context, 'Backup password saved');
              },
              child: Text(has ? 'Change' : 'Set'),
            ),
          ),
        );
      },
    );
  }
}

class _DrivePanel extends StatefulWidget {
  const _DrivePanel();

  @override
  State<_DrivePanel> createState() => _DrivePanelState();
}

class _DrivePanelState extends State<_DrivePanel> {
  bool _busy = false;

  Future<bool> _ensurePassword() async {
    final services = context.read<AppServices>();
    if (await services.settings.hasBackupPassword()) return true;
    if (!mounted) return false;
    final pw = await askNewPassword(context);
    if (pw == null) return false;
    await services.settings.setBackupPassword(pw);
    return true;
  }

  Future<void> _connect() async {
    final services = context.read<AppServices>();
    setState(() => _busy = true);
    try {
      final email = await services.drive.signIn();
      if (email != null) await services.settings.setDriveEmail(email);
    } catch (e) {
      if (mounted) {
        showSnack(context, 'Google sign-in failed. Check the Google Cloud setup in the README. ($e)');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    final services = context.read<AppServices>();
    final ok = await confirmDialog(context,
        title: 'Disconnect Google?',
        message: 'Backups already in Google Drive stay there. Automatic backup stops.',
        confirmLabel: 'Disconnect');
    if (!ok) return;
    await services.drive.signOut();
    await services.settings.setDriveEmail(null);
    await services.settings.setAutoBackup(false);
  }

  Future<void> _backupNow() async {
    if (!await _ensurePassword() || !mounted) return;
    final services = context.read<AppServices>();
    final ok = await runWithProgress(context, 'Backing up to Google Drive…', services.backupToDrive);
    if (ok && mounted) showSnack(context, 'Backup saved to Google Drive');
  }

  Future<void> _restore() async {
    final services = context.read<AppServices>();
    List<DriveBackup> list = const [];
    final ok = await runWithProgress(context, 'Loading backups…', () async {
      list = await services.drive.listBackups();
    });
    if (!ok || !mounted) return;
    if (list.isEmpty) {
      showSnack(context, 'No backups found in Google Drive.');
      return;
    }
    final fmt = DateFormat('d MMM y · h:mm a');
    final chosen = await showModalBottomSheet<DriveBackup>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Choose a backup', style: TextStyle(fontWeight: FontWeight.w700))),
              for (final b in list)
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: Text(b.createdAt == null ? b.name : fmt.format(b.createdAt!)),
                  subtitle: Text(formatBytes(b.size)),
                  onTap: () => Navigator.pop(ctx, b),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    Uint8List? bytes;
    final got = await runWithProgress(context, 'Downloading backup…', () async {
      bytes = await services.drive.download(chosen.id);
    });
    if (!got || bytes == null || !mounted) return;
    await restoreFlow(context, bytes!);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final email = settings.driveEmail;
    final last = settings.lastDriveBackup;
    if (email == null) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Sign in with your Gmail account to keep encrypted backups in your own Google Drive. '
              'Backups are encrypted on this phone before upload, so Google cannot read them.',
              style: TextStyle(height: 1.45),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : _connect,
              icon: const Icon(Icons.account_circle_outlined),
              label: Text(_busy ? 'Connecting…' : 'Continue with Google'),
            ),
          ],
        ),
      );
    }
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(child: Text(email.substring(0, 1).toUpperCase())),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      last == null ? 'Connected · no backup yet' : 'Last backup ${DateFormat('d MMM, h:mm a').format(last)}',
                      style: TextStyle(fontSize: 12.5, color: mutedColor(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Automatic backup'),
            subtitle: const Text('Once a day, when you open the app'),
            value: settings.autoBackup,
            onChanged: (v) async {
              if (v && !await _ensurePassword()) return;
              await settings.setAutoBackup(v);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include images, videos and files'),
            subtitle: const Text('Turn off to back up only text and data (much smaller)'),
            value: settings.includeMedia,
            onChanged: settings.setIncludeMedia,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(onPressed: _backupNow, icon: const Icon(Icons.cloud_upload_outlined), label: const Text('Back up now')),
              OutlinedButton.icon(onPressed: _restore, icon: const Icon(Icons.cloud_download_outlined), label: const Text('Restore')),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              onPressed: _disconnect,
              child: const Text('Disconnect Google account'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalBackupPanel extends StatelessWidget {
  const _LocalBackupPanel();

  Future<void> _export(BuildContext context) async {
    final services = context.read<AppServices>();
    var pw = await services.settings.backupPassword();
    if (pw == null || pw.isEmpty) {
      if (!context.mounted) return;
      pw = await askNewPassword(context);
      if (pw == null) return;
      await services.settings.setBackupPassword(pw);
    }
    if (!context.mounted) return;
    Uint8List? bytes;
    final String password = pw!;
    final ok = await runWithProgress(context, 'Creating backup…', () async {
      bytes = await services.backup.createBackup(password: password, includeMedia: services.settings.includeMedia);
    });
    if (!ok || bytes == null) return;
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save backup',
      fileName: BackupService.suggestedFileName(DateTime.now()),
      bytes: bytes,
    );
    if (path != null && context.mounted) showSnack(context, 'Backup saved');
  }

  Future<void> _import(BuildContext context) async {
    final res = await FilePicker.platform.pickFiles(type: FileType.any, withData: false);
    final f = res?.files.single;
    if (f == null) return;
    Uint8List? bytes = f.bytes;
    if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
    if (bytes == null || !context.mounted) return;
    await restoreFlow(context, bytes);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Save an encrypted backup file to your phone (for example to Downloads), or restore from one.',
              style: TextStyle(height: 1.45)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include images, videos and files'),
            value: settings.includeMedia,
            onChanged: settings.setIncludeMedia,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                  onPressed: () => _export(context), icon: const Icon(Icons.save_alt), label: const Text('Export backup file')),
              OutlinedButton.icon(
                  onPressed: () => _import(context), icon: const Icon(Icons.restore), label: const Text('Restore from file')),
            ],
          ),
        ],
      ),
    );
  }
}

class _AboutPanel extends StatelessWidget {
  const _AboutPanel();

  Future<int> _mediaSize(Directory dir) async {
    var total = 0;
    if (!await dir.exists()) return 0;
    await for (final e in dir.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final services = context.read<AppServices>();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Content Workspace 1.0.0', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('All data is stored only on this phone. The database is encrypted.',
              style: TextStyle(color: mutedColor(context))),
          const SizedBox(height: 8),
          FutureBuilder<int>(
            future: _mediaSize(services.repo.mediaDir),
            builder: (context, snap) => Text(
              snap.hasData ? 'Files stored: ${formatBytes(snap.data!)}' : 'Files stored: calculating…',
              style: TextStyle(color: mutedColor(context)),
            ),
          ),
        ],
      ),
    );
  }
}
