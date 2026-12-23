import 'dart:convert';
import 'dart:io' show File;
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;

import '../data/repository.dart';

/// Thrown when a backup can't be opened (wrong password or damaged file).
class BackupException implements Exception {
  BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Builds and restores encrypted backups.
///
/// File layout: "CWBK1" (5 bytes) | salt (16) | nonce (12) | ciphertext | MAC (16).
/// The key comes from the backup password with PBKDF2-HMAC-SHA256, and the
/// content is a zip holding data.json plus, optionally, every media file.
class BackupService {
  BackupService(this._repo);

  final Repository _repo;

  static const _magic = 'CWBK1';
  static const _iterations = 120000;
  static const fileExtension = 'cwbackup';

  static final _aes = AesGcm.with256bits();

  static String suggestedFileName(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return 'content-workspace-${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}.$fileExtension';
  }

  Future<SecretKey> _deriveKey(String password, List<int> salt) {
    final pbkdf2 = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: _iterations, bits: 256);
    return pbkdf2.deriveKeyFromPassword(password: password, nonce: salt);
  }

  /// Creates an encrypted backup of everything in the app.
  Future<Uint8List> createBackup({required String password, required bool includeMedia}) async {
    final archive = Archive();

    final data = await _repo.appDb.exportAll();
    final json = utf8.encode(jsonEncode({
      'format': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'includesMedia': includeMedia,
      'tables': data,
    }));
    archive.addFile(ArchiveFile('data.json', json.length, json));

    if (includeMedia) {
      for (final rel in await _repo.allMediaPaths()) {
        final f = _repo.fileFor(rel);
        if (!await f.exists()) continue;
        final bytes = await f.readAsBytes();
        archive.addFile(ArchiveFile('media/${rel.replaceAll('\\', '/')}', bytes.length, bytes));
      }
    }

    final zipped = ZipEncoder().encode(archive);
    if (zipped == null) throw BackupException('Could not create the backup.');

    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final nonce = _aes.newNonce();
    final key = await _deriveKey(password, salt);
    final box = await _aes.encrypt(zipped, secretKey: key, nonce: nonce);

    final out = BytesBuilder(copy: false)
      ..add(ascii.encode(_magic))
      ..add(salt)
      ..add(box.concatenation());
    return out.toBytes();
  }

  /// Replaces all app data with the contents of [encrypted].
  Future<void> restoreBackup(Uint8List encrypted, String password) async {
    final magicLen = _magic.length;
    if (encrypted.length < magicLen + 16 + 12 + 16 ||
        ascii.decode(encrypted.sublist(0, magicLen), allowInvalid: true) != _magic) {
      throw BackupException('This is not a Content Workspace backup file.');
    }
    final salt = encrypted.sublist(magicLen, magicLen + 16);
    final rest = encrypted.sublist(magicLen + 16);
    final key = await _deriveKey(password, salt);

    List<int> zipped;
    try {
      final box = SecretBox.fromConcatenation(rest, nonceLength: 12, macLength: 16);
      zipped = await _aes.decrypt(box, secretKey: key);
    } on SecretBoxAuthenticationError {
      throw BackupException('Wrong backup password, or the file is damaged.');
    }

    final archive = ZipDecoder().decodeBytes(zipped);
    ArchiveFile? dataFile;
    for (final f in archive.files) {
      if (f.name == 'data.json') dataFile = f;
    }
    if (dataFile == null) throw BackupException('The backup has no data in it.');

    final decoded = jsonDecode(utf8.decode(dataFile.content as List<int>)) as Map<String, dynamic>;
    final tables = decoded['tables'] as Map<String, dynamic>;
    final includesMedia = decoded['includesMedia'] == true;

    if (includesMedia) {
      final mediaDir = _repo.mediaDir;
      if (await mediaDir.exists()) await mediaDir.delete(recursive: true);
      await mediaDir.create(recursive: true);
      for (final f in archive.files) {
        if (!f.isFile || !f.name.startsWith('media/')) continue;
        final rel = f.name.substring('media/'.length);
        // Never write outside the media folder.
        final target = p.normalize(p.join(mediaDir.path, rel));
        if (!p.isWithin(mediaDir.path, target)) continue;
        final file = File(target);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(f.content as List<int>, flush: true);
      }
    }

    await _repo.appDb.importAll(tables);
    _repo.refreshAll();
  }
}
