import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'models.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// All reads and writes go through here. Screens listen to it and reload
/// whenever [revision] changes.
class Repository extends ChangeNotifier {
  Repository(this._appDb);

  final AppDatabase _appDb;
  Database get _db => _appDb.db;
  AppDatabase get appDb => _appDb;

  int _revision = 0;
  int get revision => _revision;

  void _changed() {
    _revision++;
    notifyListeners();
  }

  /// Call after data was replaced from outside (e.g. a restore).
  void refreshAll() => _changed();

  int get _now => DateTime.now().millisecondsSinceEpoch;

  /// Insert or update by id. (INSERT OR REPLACE would delete the old row first,
  /// which fires ON DELETE CASCADE and wipes child rows.)
  Future<void> _upsert(String table, Map<String, Object?> values) async {
    final id = values['id'];
    final updated = await _db.update(table, values, where: 'id = ?', whereArgs: [id]);
    if (updated == 0) await _db.insert(table, values);
  }

  static int? _firstInt(List<Map<String, Object?>> rows) {
    if (rows.isEmpty || rows.first.isEmpty) return null;
    final v = rows.first.values.first;
    return v is int ? v : (v is num ? v.toInt() : null);
  }

  // ---------------------------------------------------------------- files on disk

  Directory get mediaDir => _appDb.mediaDir;

  String absolutePath(String relPath) => p.join(mediaDir.path, relPath);

  File fileFor(String relPath) => File(absolutePath(relPath));

  /// Copies [sourcePath] into the media folder under [folder]; returns the
  /// relative path of the copy.
  Future<String> _importToMedia(String sourcePath, String folder) async {
    final ext = p.extension(sourcePath).toLowerCase();
    final rel = p.join(folder, '${newId()}$ext');
    final target = File(absolutePath(rel));
    await target.parent.create(recursive: true);
    await File(sourcePath).copy(target.path);
    return rel;
  }

  Future<void> _deleteMedia(String? relPath) async {
    if (relPath == null || relPath.isEmpty) return;
    try {
      final f = fileFor(relPath);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // A missing file is not an error worth surfacing.
    }
  }

  // ---------------------------------------------------------------- accounts

  Future<List<Account>> accounts({SocialPlatform? platform}) async {
    final rows = await _db.query(
      'accounts',
      where: platform == null ? null : 'platform = ?',
      whereArgs: platform == null ? null : [platform.key],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Account.fromMap).toList();
  }

  Future<Account?> account(String id) async {
    final rows = await _db.query('accounts', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Account.fromMap(rows.first);
  }

  Future<void> saveAccount(Account a) async {
    a.updatedAt = _now;
    await _upsert('accounts', a.toMap());
    _changed();
  }

  /// Copies a picked branding image into the account's folder.
  Future<String> importBrandingImage(String accountId, String sourcePath) =>
      _importToMedia(sourcePath, p.join('accounts', accountId, 'branding'));

  Future<void> deleteBrandingImage(String? relPath) => _deleteMedia(relPath);

  Future<void> deleteAccount(String id) async {
    // Prompts on episodes/stories of this account are removed by account_id.
    await _db.delete('prompts', where: 'account_id = ?', whereArgs: [id]);
    await _db.delete('files', where: 'account_id = ? AND owner_type != ?', whereArgs: [id, FileOwner.shared.name]);
    await _db.delete('accounts', where: 'id = ?', whereArgs: [id]);
    final dir = Directory(absolutePath(p.join('accounts', id)));
    if (await dir.exists()) await dir.delete(recursive: true);
    _changed();
  }

  /// (stories, episodes, prompts) for an account card.
  Future<(int, int, int)> accountCounts(String accountId) async {
    final s = _firstInt(
            await _db.rawQuery('SELECT COUNT(*) FROM stories WHERE account_id = ?', [accountId])) ??
        0;
    final e = _firstInt(
            await _db.rawQuery('SELECT COUNT(*) FROM episodes WHERE account_id = ?', [accountId])) ??
        0;
    final pr = _firstInt(await _db.rawQuery(
            'SELECT COUNT(*) FROM prompts WHERE scope = ? AND owner_id = ?', [PromptScope.account.name, accountId])) ??
        0;
    return (s, e, pr);
  }

  // ---------------------------------------------------------------- stories

  Future<List<Story>> stories(String accountId) async {
    final rows = await _db.query('stories', where: 'account_id = ?', whereArgs: [accountId], orderBy: 'updated_at DESC');
    return rows.map(Story.fromMap).toList();
  }

  Future<Story?> story(String id) async {
    final rows = await _db.query('stories', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Story.fromMap(rows.first);
  }

  Future<void> saveStory(Story s) async {
    s.updatedAt = _now;
    await _upsert('stories', s.toMap());
    _changed();
  }

  Future<void> deleteStory(String id) async {
    final episodeIds = (await _db.query('episodes', columns: ['id'], where: 'story_id = ?', whereArgs: [id]))
        .map((r) => r['id'] as String)
        .toList();
    for (final eid in episodeIds) {
      await _deleteOwnedContent(FileOwner.episode, eid);
    }
    await _deleteOwnedContent(FileOwner.story, id);
    await _db.delete('stories', where: 'id = ?', whereArgs: [id]);
    _changed();
  }

  /// (episodes, files incl. links, last updated) for a story card.
  Future<(int, int)> storyCounts(String storyId) async {
    final e = _firstInt(
            await _db.rawQuery('SELECT COUNT(*) FROM episodes WHERE story_id = ?', [storyId])) ??
        0;
    final f = _firstInt(await _db.rawQuery('''
          SELECT
            (SELECT COUNT(*) FROM files WHERE owner_type = 'story' AND owner_id = ?) +
            (SELECT COUNT(*) FROM links WHERE owner_type = 'story' AND owner_id = ?) +
            (SELECT COUNT(*) FROM files WHERE owner_type = 'episode' AND owner_id IN (SELECT id FROM episodes WHERE story_id = ?)) +
            (SELECT COUNT(*) FROM links WHERE owner_type = 'episode' AND owner_id IN (SELECT id FROM episodes WHERE story_id = ?))
          ''', [storyId, storyId, storyId, storyId])) ??
        0;
    return (e, f);
  }

  // ---------------------------------------------------------------- episodes

  Future<List<Episode>> episodes(String storyId) async {
    final rows = await _db.query('episodes', where: 'story_id = ?', whereArgs: [storyId], orderBy: 'number, created_at');
    return rows.map(Episode.fromMap).toList();
  }

  Future<Episode?> episode(String id) async {
    final rows = await _db.query('episodes', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Episode.fromMap(rows.first);
  }

  Future<int> nextEpisodeNumber(String storyId) async {
    final max = _firstInt(
        await _db.rawQuery('SELECT MAX(number) FROM episodes WHERE story_id = ?', [storyId]));
    return (max ?? 0) + 1;
  }

  Future<void> saveEpisode(Episode e) async {
    e.updatedAt = _now;
    await _upsert('episodes', e.toMap());
    // Touch the story so it moves to the top of "recently edited".
    await _db.update('stories', {'updated_at': _now}, where: 'id = ?', whereArgs: [e.storyId]);
    _changed();
  }

  Future<void> deleteEpisode(String id) async {
    await _deleteOwnedContent(FileOwner.episode, id);
    await _db.delete('episodes', where: 'id = ?', whereArgs: [id]);
    _changed();
  }

  /// Episodes with their story and account, newest first.
  Future<List<EpisodeWithContext>> recentEpisodes({
    SocialPlatform? platform,
    String? accountId,
    EpisodeStatus? status,
    int limit = 20,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (platform != null) {
      where.add('a.platform = ?');
      args.add(platform.key);
    }
    if (accountId != null) {
      where.add('a.id = ?');
      args.add(accountId);
    }
    if (status != null) {
      where.add('e.status = ?');
      args.add(status.name);
    }
    final rows = await _db.rawQuery('''
      SELECT e.*,
        s.id AS s_id, s.account_id AS s_account_id, s.title AS s_title, s.main_story AS s_main_story,
        s.created_at AS s_created_at, s.updated_at AS s_updated_at,
        a.id AS a_id, a.platform AS a_platform, a.name AS a_name, a.handle AS a_handle,
        a.avatar_path AS a_avatar_path
      FROM episodes e
      JOIN stories s ON s.id = e.story_id
      JOIN accounts a ON a.id = e.account_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY e.updated_at DESC
      LIMIT ?
    ''', [...args, limit]);
    return rows.map((r) {
      final story = Story(
        id: r['s_id'] as String,
        accountId: r['s_account_id'] as String,
        title: r['s_title'] as String,
        mainStory: (r['s_main_story'] as String?) ?? '',
        createdAt: r['s_created_at'] as int?,
        updatedAt: r['s_updated_at'] as int?,
      );
      final account = Account(
        id: r['a_id'] as String,
        platform: SocialPlatformX.parse(r['a_platform'] as String),
        name: r['a_name'] as String,
        handle: (r['a_handle'] as String?) ?? '',
        avatarPath: r['a_avatar_path'] as String?,
      );
      return EpisodeWithContext(episode: Episode.fromMap(r), story: story, account: account);
    }).toList();
  }

  /// Episodes scheduled from now on, soonest first.
  Future<List<EpisodeWithContext>> upcoming({SocialPlatform? platform, String? accountId, int limit = 10}) async {
    final all = await recentEpisodes(platform: platform, accountId: accountId, limit: 500);
    final now = _now;
    final list = all.where((x) => x.episode.pubSchedule != null && x.episode.pubSchedule! >= now).toList()
      ..sort((a, b) => a.episode.pubSchedule!.compareTo(b.episode.pubSchedule!));
    return list.take(limit).toList();
  }

  Future<DashboardStats> stats({SocialPlatform? platform, String? accountId}) async {
    final accWhere = <String>[];
    final accArgs = <Object?>[];
    if (platform != null) {
      accWhere.add('platform = ?');
      accArgs.add(platform.key);
    }
    if (accountId != null) {
      accWhere.add('id = ?');
      accArgs.add(accountId);
    }
    final accFilter = accWhere.isEmpty ? '' : 'WHERE ${accWhere.join(' AND ')}';
    final accRows = await _db.rawQuery('SELECT platform, COUNT(*) AS c FROM accounts $accFilter GROUP BY platform', accArgs);
    var yt = 0, ig = 0;
    for (final r in accRows) {
      if (r['platform'] == SocialPlatform.youtube.key) yt = r['c'] as int;
      if (r['platform'] == SocialPlatform.instagram.key) ig = r['c'] as int;
    }
    final scoped = 'account_id IN (SELECT id FROM accounts $accFilter)';
    final stories =
        _firstInt(await _db.rawQuery('SELECT COUNT(*) FROM stories WHERE $scoped', accArgs)) ?? 0;
    final statusRows =
        await _db.rawQuery('SELECT status, COUNT(*) AS c FROM episodes WHERE $scoped GROUP BY status', accArgs);
    final byStatus = <EpisodeStatus, int>{};
    var episodes = 0;
    for (final r in statusRows) {
      final s = EpisodeStatusX.parse(r['status'] as String?);
      final c = r['c'] as int;
      byStatus[s] = (byStatus[s] ?? 0) + c;
      episodes += c;
    }
    return DashboardStats(
      accounts: yt + ig,
      youtubeAccounts: yt,
      instagramAccounts: ig,
      stories: stories,
      episodes: episodes,
      byStatus: byStatus,
    );
  }

  // ---------------------------------------------------------------- prompts

  Future<List<Prompt>> prompts(PromptScope scope, {String? ownerId}) async {
    final rows = await _db.query(
      'prompts',
      where: ownerId == null ? 'scope = ?' : 'scope = ? AND owner_id = ?',
      whereArgs: ownerId == null ? [scope.name] : [scope.name, ownerId],
      orderBy: 'is_default DESC, updated_at DESC',
    );
    return rows.map(Prompt.fromMap).toList();
  }

  Future<void> savePrompt(Prompt pr) async {
    pr.updatedAt = _now;
    await _upsert('prompts', pr.toMap());
    _changed();
  }

  Future<void> deletePrompt(String id) async {
    await _db.delete('prompts', where: 'id = ?', whereArgs: [id]);
    _changed();
  }

  // ---------------------------------------------------------------- files

  /// Files of a story or episode with [role], including linked shared files.
  Future<List<StoredFile>> files(FileOwner owner, String ownerId, FileRole role) async {
    final own = await _db.query(
      'files',
      where: 'owner_type = ? AND owner_id = ? AND role = ?',
      whereArgs: [owner.name, ownerId, role.name],
      orderBy: 'created_at DESC',
    );
    final linked = await _db.rawQuery('''
      SELECT f.*, l.id AS link_id FROM links l
      JOIN files f ON f.id = l.file_id
      WHERE l.owner_type = ? AND l.owner_id = ? AND l.role = ?
      ORDER BY l.created_at DESC
    ''', [owner.name, ownerId, role.name]);
    return [
      ...own.map(StoredFile.fromMap),
      ...linked.map((r) => StoredFile.fromMap(r).asLinked(r['link_id'] as String)),
    ];
  }

  Future<List<StoredFile>> sharedFiles({SharedCategory? category}) async {
    final rows = await _db.query(
      'files',
      where: category == null ? 'owner_type = ?' : 'owner_type = ? AND category = ?',
      whereArgs: category == null ? [FileOwner.shared.name] : [FileOwner.shared.name, category.name],
      orderBy: 'created_at DESC',
    );
    return rows.map(StoredFile.fromMap).toList();
  }

  Future<StoredFile> addFile({
    required FileOwner owner,
    required String ownerId,
    required String accountId,
    required FileRole role,
    required String sourcePath,
    required String name,
  }) async {
    final rel = await _importToMedia(sourcePath, p.join('accounts', accountId, 'files'));
    final f = StoredFile(
      id: newId(),
      owner: owner,
      ownerId: ownerId,
      accountId: accountId,
      role: role,
      name: name,
      relPath: rel,
      size: await fileFor(rel).length(),
    );
    await _db.insert('files', f.toMap());
    _changed();
    return f;
  }

  Future<StoredFile> addSharedFile({
    required SharedCategory category,
    required String sourcePath,
    required String name,
  }) async {
    final rel = await _importToMedia(sourcePath, 'shared');
    final f = StoredFile(
      id: newId(),
      owner: FileOwner.shared,
      ownerId: '',
      category: category,
      name: name,
      relPath: rel,
      size: await fileFor(rel).length(),
    );
    await _db.insert('files', f.toMap());
    _changed();
    return f;
  }

  Future<void> renameFile(String id, String name) async {
    await _db.update('files', {'name': name}, where: 'id = ?', whereArgs: [id]);
    _changed();
  }

  /// Deletes a file and its copy on disk. For a shared file this also removes
  /// every link to it.
  Future<void> deleteFile(StoredFile f) async {
    await _db.delete('files', where: 'id = ?', whereArgs: [f.id]);
    await _deleteMedia(f.relPath);
    _changed();
  }

  Future<int> linkCount(String fileId) async =>
      _firstInt(await _db.rawQuery('SELECT COUNT(*) FROM links WHERE file_id = ?', [fileId])) ?? 0;

  /// Links a Shared Library file into a story or episode (no copy is made).
  Future<void> linkShared({
    required FileOwner owner,
    required String ownerId,
    required String accountId,
    required String fileId,
    required FileRole role,
  }) async {
    final exists = _firstInt(await _db.rawQuery(
          'SELECT COUNT(*) FROM links WHERE owner_type = ? AND owner_id = ? AND file_id = ? AND role = ?',
          [owner.name, ownerId, fileId, role.name],
        )) ??
        0;
    if (exists > 0) return;
    await _db.insert('links', {
      'id': newId(),
      'owner_type': owner.name,
      'owner_id': ownerId,
      'account_id': accountId,
      'file_id': fileId,
      'role': role.name,
      'created_at': _now,
    });
    _changed();
  }

  Future<void> unlink(String linkId) async {
    await _db.delete('links', where: 'id = ?', whereArgs: [linkId]);
    _changed();
  }

  /// Removes files, links and prompts that belong to a story or episode.
  Future<void> _deleteOwnedContent(FileOwner owner, String ownerId) async {
    final rows = await _db.query('files',
        columns: ['rel_path'], where: 'owner_type = ? AND owner_id = ?', whereArgs: [owner.name, ownerId]);
    for (final r in rows) {
      await _deleteMedia(r['rel_path'] as String?);
    }
    await _db.delete('files', where: 'owner_type = ? AND owner_id = ?', whereArgs: [owner.name, ownerId]);
    await _db.delete('links', where: 'owner_type = ? AND owner_id = ?', whereArgs: [owner.name, ownerId]);
    final scope = owner == FileOwner.story ? PromptScope.story : PromptScope.episode;
    await _db.delete('prompts', where: 'scope = ? AND owner_id = ?', whereArgs: [scope.name, ownerId]);
  }

  // ---------------------------------------------------------------- search

  Future<SearchResults> search(String query) async {
    final q = '%${query.trim()}%';
    if (query.trim().isEmpty) return const SearchResults.empty();
    final acc = await _db.query('accounts',
        where: 'name LIKE ? OR handle LIKE ? OR bio LIKE ? OR hashtags LIKE ?',
        whereArgs: [q, q, q, q],
        limit: 20);
    final stories = await _db.query('stories', where: 'title LIKE ? OR main_story LIKE ?', whereArgs: [q, q], limit: 30);
    final eps = await _db.rawQuery('''
      SELECT e.id FROM episodes e
      WHERE e.title LIKE ? OR e.script LIKE ? OR e.pub_title LIKE ? OR e.pub_description LIKE ? OR e.pub_tags LIKE ?
      ORDER BY e.updated_at DESC LIMIT 30
    ''', [q, q, q, q, q]);
    final epIds = eps.map((r) => r['id'] as String).toSet();
    final epCtx = epIds.isEmpty
        ? <EpisodeWithContext>[]
        : (await recentEpisodes(limit: 100000)).where((x) => epIds.contains(x.episode.id)).toList();
    final prompts = await _db.query('prompts', where: 'title LIKE ? OR body LIKE ?', whereArgs: [q, q], limit: 30);
    return SearchResults(
      accounts: acc.map(Account.fromMap).toList(),
      stories: stories.map(Story.fromMap).toList(),
      episodes: epCtx,
      prompts: prompts.map(Prompt.fromMap).toList(),
    );
  }

  // ---------------------------------------------------------------- backup helpers

  /// Relative paths of every file on disk that the database points to.
  Future<List<String>> allMediaPaths() async {
    final out = <String>{};
    for (final r in await _db.query('files', columns: ['rel_path'])) {
      out.add(r['rel_path'] as String);
    }
    for (final r in await _db.query('accounts', columns: ['avatar_path', 'logo_path', 'banner_path', 'cover_path'])) {
      for (final v in r.values) {
        if (v is String && v.isNotEmpty) out.add(v);
      }
    }
    return out.toList();
  }
}

class SearchResults {
  const SearchResults({required this.accounts, required this.stories, required this.episodes, required this.prompts});
  const SearchResults.empty()
      : accounts = const [],
        stories = const [],
        episodes = const [],
        prompts = const [];

  final List<Account> accounts;
  final List<Story> stories;
  final List<EpisodeWithContext> episodes;
  final List<Prompt> prompts;

  bool get isEmpty => accounts.isEmpty && stories.isEmpty && episodes.isEmpty && prompts.isEmpty;
}
