import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../data/repository.dart';
import 'backup_service.dart';
import 'drive_service.dart';
import 'lock_service.dart';
import 'settings_service.dart';

/// Bundles the app's services so screens can reach them through Provider.
class AppServices {
  AppServices({required this.repo, required this.settings})
      : backup = BackupService(repo),
        drive = DriveService(),
        lock = LockService();

  final Repository repo;
  final SettingsService settings;
  final BackupService backup;
  final DriveService drive;
  final LockService lock;

  bool _autoRunning = false;

  /// Creates a backup with the saved password and uploads it to Drive.
  Future<void> backupToDrive() async {
    final password = await settings.backupPassword();
    if (password == null || password.isEmpty) {
      throw BackupException('Set a backup password first.');
    }
    final now = DateTime.now();
    final Uint8List bytes = await backup.createBackup(password: password, includeMedia: settings.includeMedia);
    await drive.upload(bytes, BackupService.suggestedFileName(now));
    await settings.setLastDriveBackup(now);
    try {
      await drive.pruneOld(keep: 5);
    } catch (e) {
      debugPrint('Could not remove old backups: $e');
    }
  }

  /// Runs a Drive backup when automatic backup is on and the last one is
  /// more than a day old. Silent: failures are only logged.
  Future<void> maybeAutoBackup() async {
    if (_autoRunning || !settings.autoBackup || settings.driveEmail == null) return;
    final last = settings.lastDriveBackup;
    if (last != null && DateTime.now().difference(last) < const Duration(hours: 24)) return;
    if (!await settings.hasBackupPassword()) return;
    _autoRunning = true;
    try {
      final email = await drive.signInSilently();
      if (email == null) return;
      await backupToDrive();
    } catch (e) {
      debugPrint('Automatic backup failed: $e');
    } finally {
      _autoRunning = false;
    }
  }
}
