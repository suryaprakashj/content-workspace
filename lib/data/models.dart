import 'package:flutter/material.dart';

import '../core/theme.dart';

enum SocialPlatform { youtube, instagram }

extension SocialPlatformX on SocialPlatform {
  String get key => name;
  String get label => this == SocialPlatform.youtube ? 'YouTube' : 'Instagram';
  String get accountNoun => this == SocialPlatform.youtube ? 'channel' : 'account';
  String get accountNounPlural => this == SocialPlatform.youtube ? 'channels' : 'accounts';
  String get bioLabel => this == SocialPlatform.youtube ? 'Channel description' : 'Instagram bio';
  String get descriptionLabel => this == SocialPlatform.youtube ? 'Description' : 'Caption';
  Color get color => this == SocialPlatform.youtube ? AppColors.youtube : AppColors.instagram;
  IconData get icon => this == SocialPlatform.youtube ? Icons.smart_display_outlined : Icons.camera_alt_outlined;

  static SocialPlatform parse(String v) => v == 'instagram' ? SocialPlatform.instagram : SocialPlatform.youtube;
}

enum EpisodeStatus { draft, scripting, ready, scheduled, published }

extension EpisodeStatusX on EpisodeStatus {
  String get label => switch (this) {
        EpisodeStatus.draft => 'Draft',
        EpisodeStatus.scripting => 'Scripting',
        EpisodeStatus.ready => 'Ready',
        EpisodeStatus.scheduled => 'Scheduled',
        EpisodeStatus.published => 'Published',
      };

  /// (foreground, background) for light and dark themes.
  (Color, Color) colors(Brightness b) {
    final dark = b == Brightness.dark;
    return switch (this) {
      EpisodeStatus.draft => dark
          ? (const Color(0xFFC9C9CF), const Color(0xFF2C2C33))
          : (const Color(0xFF55555C), const Color(0xFFEFEFEA)),
      EpisodeStatus.scripting => dark
          ? (const Color(0xFFFFC978), const Color(0xFF3A2A12))
          : (const Color(0xFF8A4B00), const Color(0xFFFFF1DC)),
      EpisodeStatus.ready => dark
          ? (const Color(0xFFC4B5FD), const Color(0xFF2B2550))
          : (const Color(0xFF5B21B6), const Color(0xFFEDE9FE)),
      EpisodeStatus.scheduled => dark
          ? (const Color(0xFF9DBBFF), const Color(0xFF1C2747))
          : (const Color(0xFF1D4ED8), const Color(0xFFE6EEFF)),
      EpisodeStatus.published => dark
          ? (const Color(0xFF86E0AE), const Color(0xFF15301F))
          : (const Color(0xFF146C43), const Color(0xFFE3F5EA)),
    };
  }

  static EpisodeStatus parse(String? v) =>
      EpisodeStatus.values.firstWhere((s) => s.name == v, orElse: () => EpisodeStatus.draft);
}

int _now() => DateTime.now().millisecondsSinceEpoch;

class Account {
  Account({
    required this.id,
    required this.platform,
    required this.name,
    this.handle = '',
    this.bio = '',
    this.guidelines = '',
    this.hashtags = '',
    this.publishingNotes = '',
    this.avatarPath,
    this.logoPath,
    this.bannerPath,
    this.coverPath,
    int? createdAt,
    int? updatedAt,
  })  : createdAt = createdAt ?? _now(),
        updatedAt = updatedAt ?? _now();

  final String id;
  final SocialPlatform platform;
  String name;
  String handle;
  String bio;
  String guidelines;
  String hashtags;
  String publishingNotes;
  String? avatarPath;
  String? logoPath;
  String? bannerPath;
  String? coverPath;
  final int createdAt;
  int updatedAt;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  List<String> get hashtagList => splitTags(hashtags);

  Map<String, Object?> toMap() => {
        'id': id,
        'platform': platform.key,
        'name': name,
        'handle': handle,
        'bio': bio,
        'guidelines': guidelines,
        'hashtags': hashtags,
        'publishing_notes': publishingNotes,
        'avatar_path': avatarPath,
        'logo_path': logoPath,
        'banner_path': bannerPath,
        'cover_path': coverPath,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory Account.fromMap(Map<String, Object?> m) => Account(
        id: m['id'] as String,
        platform: SocialPlatformX.parse(m['platform'] as String),
        name: m['name'] as String,
        handle: (m['handle'] as String?) ?? '',
        bio: (m['bio'] as String?) ?? '',
        guidelines: (m['guidelines'] as String?) ?? '',
        hashtags: (m['hashtags'] as String?) ?? '',
        publishingNotes: (m['publishing_notes'] as String?) ?? '',
        avatarPath: m['avatar_path'] as String?,
        logoPath: m['logo_path'] as String?,
        bannerPath: m['banner_path'] as String?,
        coverPath: m['cover_path'] as String?,
        createdAt: m['created_at'] as int?,
        updatedAt: m['updated_at'] as int?,
      );
}

class Story {
  Story({
    required this.id,
    required this.accountId,
    required this.title,
    this.mainStory = '',
    int? createdAt,
    int? updatedAt,
  })  : createdAt = createdAt ?? _now(),
        updatedAt = updatedAt ?? _now();

  final String id;
  final String accountId;
  String title;
  String mainStory;
  final int createdAt;
  int updatedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'account_id': accountId,
        'title': title,
        'main_story': mainStory,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory Story.fromMap(Map<String, Object?> m) => Story(
        id: m['id'] as String,
        accountId: m['account_id'] as String,
        title: m['title'] as String,
        mainStory: (m['main_story'] as String?) ?? '',
        createdAt: m['created_at'] as int?,
        updatedAt: m['updated_at'] as int?,
      );
}

class Episode {
  Episode({
    required this.id,
    required this.storyId,
    required this.accountId,
    required this.number,
    required this.title,
    this.script = '',
    this.status = EpisodeStatus.draft,
    this.pubTitle = '',
    this.pubDescription = '',
    this.pubTags = '',
    this.pubSchedule,
    this.pubUrl = '',
    int? createdAt,
    int? updatedAt,
  })  : createdAt = createdAt ?? _now(),
        updatedAt = updatedAt ?? _now();

  final String id;
  final String storyId;
  final String accountId;
  int number;
  String title;
  String script;
  EpisodeStatus status;
  String pubTitle;
  String pubDescription;
  String pubTags;

  /// Milliseconds since epoch, local time.
  int? pubSchedule;
  String pubUrl;
  final int createdAt;
  int updatedAt;

  String get numberLabel => number.toString().padLeft(2, '0');

  Map<String, Object?> toMap() => {
        'id': id,
        'story_id': storyId,
        'account_id': accountId,
        'number': number,
        'title': title,
        'script': script,
        'status': status.name,
        'pub_title': pubTitle,
        'pub_description': pubDescription,
        'pub_tags': pubTags,
        'pub_schedule': pubSchedule,
        'pub_url': pubUrl,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory Episode.fromMap(Map<String, Object?> m) => Episode(
        id: m['id'] as String,
        storyId: m['story_id'] as String,
        accountId: m['account_id'] as String,
        number: (m['number'] as int?) ?? 1,
        title: m['title'] as String,
        script: (m['script'] as String?) ?? '',
        status: EpisodeStatusX.parse(m['status'] as String?),
        pubTitle: (m['pub_title'] as String?) ?? '',
        pubDescription: (m['pub_description'] as String?) ?? '',
        pubTags: (m['pub_tags'] as String?) ?? '',
        pubSchedule: m['pub_schedule'] as int?,
        pubUrl: (m['pub_url'] as String?) ?? '',
        createdAt: m['created_at'] as int?,
        updatedAt: m['updated_at'] as int?,
      );
}

/// Where a prompt lives.
enum PromptScope { global, account, story, episode }

class Prompt {
  Prompt({
    required this.id,
    required this.scope,
    this.ownerId,
    this.accountId,
    required this.title,
    required this.body,
    this.category = '',
    this.isDefault = false,
    int? createdAt,
    int? updatedAt,
  })  : createdAt = createdAt ?? _now(),
        updatedAt = updatedAt ?? _now();

  final String id;
  final PromptScope scope;

  /// Account, story or episode id; null for global prompts.
  final String? ownerId;

  /// Account the prompt belongs to; null for global prompts.
  final String? accountId;
  String title;
  String body;
  String category;
  bool isDefault;
  final int createdAt;
  int updatedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'scope': scope.name,
        'owner_id': ownerId,
        'account_id': accountId,
        'title': title,
        'body': body,
        'category': category,
        'is_default': isDefault ? 1 : 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory Prompt.fromMap(Map<String, Object?> m) => Prompt(
        id: m['id'] as String,
        scope: PromptScope.values.firstWhere((s) => s.name == m['scope'], orElse: () => PromptScope.global),
        ownerId: m['owner_id'] as String?,
        accountId: m['account_id'] as String?,
        title: m['title'] as String,
        body: (m['body'] as String?) ?? '',
        category: (m['category'] as String?) ?? '',
        isDefault: (m['is_default'] as int? ?? 0) == 1,
        createdAt: m['created_at'] as int?,
        updatedAt: m['updated_at'] as int?,
      );
}

/// Owner of a stored file.
enum FileOwner { story, episode, shared }

/// Role of a file inside a story or episode.
enum FileRole { reference, finalAsset }

/// Folder of a Shared Library file.
enum SharedCategory { character, image, background, document }

extension SharedCategoryX on SharedCategory {
  String get label => switch (this) {
        SharedCategory.character => 'Characters',
        SharedCategory.image => 'Images',
        SharedCategory.background => 'Backgrounds',
        SharedCategory.document => 'Documents',
      };
  IconData get icon => switch (this) {
        SharedCategory.character => Icons.face_retouching_natural_outlined,
        SharedCategory.image => Icons.image_outlined,
        SharedCategory.background => Icons.landscape_outlined,
        SharedCategory.document => Icons.description_outlined,
      };
}

class StoredFile {
  StoredFile({
    required this.id,
    required this.owner,
    required this.ownerId,
    this.accountId,
    this.role = FileRole.reference,
    this.category,
    required this.name,
    required this.relPath,
    this.size = 0,
    int? createdAt,
    this.linkId,
  }) : createdAt = createdAt ?? _now();

  final String id;
  final FileOwner owner;

  /// Story or episode id; empty string for shared files.
  final String ownerId;
  final String? accountId;
  final FileRole role;
  final SharedCategory? category;
  String name;

  /// Path relative to the app's media folder.
  final String relPath;
  final int size;
  final int createdAt;

  /// Set when this file is shown through a link from the Shared Library.
  final String? linkId;

  bool get isLinked => linkId != null;

  String get extension {
    final dot = name.lastIndexOf('.');
    return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  }

  bool get isImage => const ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic'].contains(extension);
  bool get isVideo => const ['mp4', 'mov', 'mkv', 'webm', 'avi', '3gp', 'm4v'].contains(extension);
  bool get isAudio => const ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac'].contains(extension);

  IconData get icon {
    if (isImage) return Icons.image_outlined;
    if (isVideo) return Icons.movie_outlined;
    if (isAudio) return Icons.audiotrack_outlined;
    if (extension == 'pdf') return Icons.picture_as_pdf_outlined;
    return Icons.insert_drive_file_outlined;
  }

  StoredFile asLinked(String linkId) => StoredFile(
        id: id,
        owner: owner,
        ownerId: ownerId,
        accountId: accountId,
        role: role,
        category: category,
        name: name,
        relPath: relPath,
        size: size,
        createdAt: createdAt,
        linkId: linkId,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'owner_type': owner.name,
        'owner_id': ownerId,
        'account_id': accountId,
        'role': role.name,
        'category': category?.name,
        'name': name,
        'rel_path': relPath,
        'size': size,
        'created_at': createdAt,
      };

  factory StoredFile.fromMap(Map<String, Object?> m) => StoredFile(
        id: m['id'] as String,
        owner: FileOwner.values.firstWhere((o) => o.name == m['owner_type'], orElse: () => FileOwner.shared),
        ownerId: (m['owner_id'] as String?) ?? '',
        accountId: m['account_id'] as String?,
        role: FileRole.values.firstWhere((r) => r.name == m['role'], orElse: () => FileRole.reference),
        category: m['category'] == null
            ? null
            : SharedCategory.values.firstWhere((c) => c.name == m['category'], orElse: () => SharedCategory.image),
        name: m['name'] as String,
        relPath: m['rel_path'] as String,
        size: (m['size'] as int?) ?? 0,
        createdAt: m['created_at'] as int?,
      );
}

/// Summary numbers for the dashboard.
class DashboardStats {
  const DashboardStats({
    required this.accounts,
    required this.youtubeAccounts,
    required this.instagramAccounts,
    required this.stories,
    required this.episodes,
    required this.byStatus,
  });

  final int accounts;
  final int youtubeAccounts;
  final int instagramAccounts;
  final int stories;
  final int episodes;
  final Map<EpisodeStatus, int> byStatus;

  int get inProgress =>
      (byStatus[EpisodeStatus.draft] ?? 0) +
      (byStatus[EpisodeStatus.scripting] ?? 0) +
      (byStatus[EpisodeStatus.ready] ?? 0);
}

/// An episode with the names needed to show where it lives.
class EpisodeWithContext {
  const EpisodeWithContext({required this.episode, required this.story, required this.account});
  final Episode episode;
  final Story story;
  final Account account;
}

List<String> splitTags(String raw) => raw
    .split(RegExp(r'[\s,]+'))
    .map((t) => t.trim())
    .where((t) => t.isNotEmpty)
    .toList();
