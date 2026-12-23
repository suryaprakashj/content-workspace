import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

/// Opens the encrypted SQLite database.
///
/// The database key is random, created on first launch and kept in the
/// Android Keystore through flutter_secure_storage, so the file is unreadable
/// outside this app.
class AppDatabase {
  AppDatabase._(this.db, this.mediaDir);

  final Database db;

  /// Folder holding every file added in the app (images, videos, documents).
  final Directory mediaDir;

  static const _keyName = 'db_key_v1';
  static const dbFileName = 'workspace.db';

  /// Tables in an order that respects foreign keys (parents first).
  static const tables = ['accounts', 'stories', 'episodes', 'prompts', 'files', 'links'];

  static Future<AppDatabase> open() async {
    const storage = FlutterSecureStorage();
    var key = await storage.read(key: _keyName);
    if (key == null || key.isEmpty) {
      final rnd = Random.secure();
      key = base64UrlEncode(List<int>.generate(32, (_) => rnd.nextInt(256)));
      await storage.write(key: _keyName, value: key);
    }

    final docs = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(docs.path, 'media'));
    if (!await mediaDir.exists()) await mediaDir.create(recursive: true);

    final dbPath = p.join(await getDatabasesPath(), dbFileName);
    final db = await openDatabase(
      dbPath,
      password: key,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
      },
    );
    return AppDatabase._(db, mediaDir);
  }

  static Future<void> _createSchema(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE accounts(
        id TEXT PRIMARY KEY,
        platform TEXT NOT NULL,
        name TEXT NOT NULL,
        handle TEXT NOT NULL DEFAULT '',
        bio TEXT NOT NULL DEFAULT '',
        guidelines TEXT NOT NULL DEFAULT '',
        hashtags TEXT NOT NULL DEFAULT '',
        publishing_notes TEXT NOT NULL DEFAULT '',
        avatar_path TEXT,
        logo_path TEXT,
        banner_path TEXT,
        cover_path TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE stories(
        id TEXT PRIMARY KEY,
        account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        main_story TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE episodes(
        id TEXT PRIMARY KEY,
        story_id TEXT NOT NULL REFERENCES stories(id) ON DELETE CASCADE,
        account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
        number INTEGER NOT NULL DEFAULT 1,
        title TEXT NOT NULL,
        script TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'draft',
        pub_title TEXT NOT NULL DEFAULT '',
        pub_description TEXT NOT NULL DEFAULT '',
        pub_tags TEXT NOT NULL DEFAULT '',
        pub_schedule INTEGER,
        pub_url TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE prompts(
        id TEXT PRIMARY KEY,
        scope TEXT NOT NULL,
        owner_id TEXT,
        account_id TEXT REFERENCES accounts(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        body TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT '',
        is_default INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE files(
        id TEXT PRIMARY KEY,
        owner_type TEXT NOT NULL,
        owner_id TEXT NOT NULL DEFAULT '',
        account_id TEXT REFERENCES accounts(id) ON DELETE CASCADE,
        role TEXT NOT NULL DEFAULT 'reference',
        category TEXT,
        name TEXT NOT NULL,
        rel_path TEXT NOT NULL,
        size INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE links(
        id TEXT PRIMARY KEY,
        owner_type TEXT NOT NULL,
        owner_id TEXT NOT NULL,
        account_id TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
        file_id TEXT NOT NULL REFERENCES files(id) ON DELETE CASCADE,
        role TEXT NOT NULL DEFAULT 'reference',
        created_at INTEGER NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_stories_account ON stories(account_id)');
    batch.execute('CREATE INDEX idx_episodes_story ON episodes(story_id)');
    batch.execute('CREATE INDEX idx_episodes_account ON episodes(account_id)');
    batch.execute('CREATE INDEX idx_prompts_owner ON prompts(scope, owner_id)');
    batch.execute('CREATE INDEX idx_files_owner ON files(owner_type, owner_id)');
    batch.execute('CREATE INDEX idx_links_owner ON links(owner_type, owner_id)');
    await batch.commit(noResult: true);
  }

  /// Every row of every table, for backups.
  Future<Map<String, List<Map<String, Object?>>>> exportAll() async {
    final out = <String, List<Map<String, Object?>>>{};
    for (final t in tables) {
      out[t] = await db.query(t);
    }
    return out;
  }

  /// Replaces all data with [data] (from [exportAll]) in one transaction.
  Future<void> importAll(Map<String, dynamic> data) async {
    await db.transaction((txn) async {
      for (final t in tables.reversed) {
        await txn.delete(t);
      }
      for (final t in tables) {
        final rows = (data[t] as List?) ?? const [];
        for (final row in rows) {
          await txn.insert(t, Map<String, Object?>.from(row as Map));
        }
      }
    });
  }
}
