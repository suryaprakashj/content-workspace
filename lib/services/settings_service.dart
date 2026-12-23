import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App preferences. Secrets (the backup password) live in the Android
/// Keystore via flutter_secure_storage; everything else in shared preferences.
class SettingsService extends ChangeNotifier {
  SettingsService._(this._prefs);

  final SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  static const _kTheme = 'theme_dark';
  static const _kLock = 'app_lock';
  static const _kAutoBackup = 'drive_auto_backup';
  static const _kIncludeMedia = 'backup_include_media';
  static const _kLastBackup = 'drive_last_backup';
  static const _kDriveEmail = 'drive_email';
  static const _kBackupPassword = 'backup_password';

  static Future<SettingsService> load() async {
    final prefs = await SharedPreferences.getInstance();
    return SettingsService._(prefs);
  }

  // Theme: Light or Dark only.
  bool get isDark => _prefs.getBool(_kTheme) ?? false;
  ThemeMode get themeMode => isDark ? ThemeMode.dark : ThemeMode.light;
  Future<void> setDark(bool v) async {
    await _prefs.setBool(_kTheme, v);
    notifyListeners();
  }

  bool get lockEnabled => _prefs.getBool(_kLock) ?? false;
  Future<void> setLockEnabled(bool v) async {
    await _prefs.setBool(_kLock, v);
    notifyListeners();
  }

  bool get autoBackup => _prefs.getBool(_kAutoBackup) ?? false;
  Future<void> setAutoBackup(bool v) async {
    await _prefs.setBool(_kAutoBackup, v);
    notifyListeners();
  }

  bool get includeMedia => _prefs.getBool(_kIncludeMedia) ?? true;
  Future<void> setIncludeMedia(bool v) async {
    await _prefs.setBool(_kIncludeMedia, v);
    notifyListeners();
  }

  DateTime? get lastDriveBackup {
    final ms = _prefs.getInt(_kLastBackup);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setLastDriveBackup(DateTime t) async {
    await _prefs.setInt(_kLastBackup, t.millisecondsSinceEpoch);
    notifyListeners();
  }

  String? get driveEmail => _prefs.getString(_kDriveEmail);
  Future<void> setDriveEmail(String? email) async {
    if (email == null) {
      await _prefs.remove(_kDriveEmail);
    } else {
      await _prefs.setString(_kDriveEmail, email);
    }
    notifyListeners();
  }

  Future<String?> backupPassword() => _secure.read(key: _kBackupPassword);

  Future<bool> hasBackupPassword() async => ((await backupPassword()) ?? '').isNotEmpty;

  Future<void> setBackupPassword(String password) async {
    await _secure.write(key: _kBackupPassword, value: password);
    notifyListeners();
  }
}
