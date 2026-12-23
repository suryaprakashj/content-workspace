import 'dart:async';
import 'dart:typed_data';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

/// A backup stored in Google Drive.
class DriveBackup {
  DriveBackup({required this.id, required this.name, required this.size, required this.createdAt});
  final String id;
  final String name;
  final int size;
  final DateTime? createdAt;
}

/// Google sign-in and Google Drive backup storage.
///
/// Uses the limited "drive.file" permission: the app can only see files it
/// created itself, kept in a "Content Workspace Backups" folder.
class DriveService {
  static const folderName = 'Content Workspace Backups';
  static const _folderMime = 'application/vnd.google-apps.folder';

  final GoogleSignIn _signIn = GoogleSignIn(scopes: [drive.DriveApi.driveFileScope]);

  GoogleSignInAccount? get currentUser => _signIn.currentUser;

  /// Restores a previous sign-in without showing any UI. Returns the email.
  Future<String?> signInSilently() async {
    try {
      final acc = await _signIn.signInSilently();
      return acc?.email;
    } catch (_) {
      return null;
    }
  }

  /// Shows the Google account picker. Returns the email, or null if cancelled.
  Future<String?> signIn() async {
    final acc = await _signIn.signIn();
    return acc?.email;
  }

  Future<void> signOut() async {
    try {
      await _signIn.disconnect();
    } catch (_) {
      await _signIn.signOut();
    }
  }

  Future<drive.DriveApi> _api() async {
    if (_signIn.currentUser == null) {
      final acc = await _signIn.signInSilently();
      if (acc == null) throw StateError('Not signed in to Google.');
    }
    final client = await _signIn.authenticatedClient();
    if (client == null) throw StateError('Google did not grant Drive access.');
    return drive.DriveApi(client);
  }

  Future<String> _folderId(drive.DriveApi api) async {
    final res = await api.files.list(
      q: "mimeType = '$_folderMime' and name = '$folderName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
    );
    final existing = res.files ?? const <drive.File>[];
    if (existing.isNotEmpty && existing.first.id != null) return existing.first.id!;
    final created = await api.files.create(
      drive.File()
        ..name = folderName
        ..mimeType = _folderMime,
      $fields: 'id',
    );
    return created.id!;
  }

  Future<void> upload(Uint8List bytes, String fileName) async {
    final api = await _api();
    final folder = await _folderId(api);
    final media = drive.Media(Stream<List<int>>.value(bytes), bytes.length,
        contentType: 'application/octet-stream');
    await api.files.create(
      drive.File()
        ..name = fileName
        ..parents = [folder],
      uploadMedia: media,
      $fields: 'id',
    );
  }

  Future<List<DriveBackup>> listBackups() async {
    final api = await _api();
    final folder = await _folderId(api);
    final res = await api.files.list(
      q: "'$folder' in parents and trashed = false",
      spaces: 'drive',
      orderBy: 'createdTime desc',
      $fields: 'files(id, name, size, createdTime)',
    );
    return (res.files ?? const <drive.File>[])
        .where((f) => f.id != null)
        .map((f) => DriveBackup(
              id: f.id!,
              name: f.name ?? 'Backup',
              size: int.tryParse(f.size ?? '') ?? 0,
              createdAt: f.createdTime?.toLocal(),
            ))
        .toList();
  }

  Future<Uint8List> download(String fileId) async {
    final api = await _api();
    final media = await api.files.get(fileId, downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in media.stream) {
      builder.add(chunk);
    }
    return builder.toBytes();
  }

  /// Keeps the newest [keep] backups and deletes older ones.
  Future<void> pruneOld({int keep = 5}) async {
    final api = await _api();
    final all = await listBackups();
    for (final b in all.skip(keep)) {
      await api.files.delete(b.id);
    }
  }
}
