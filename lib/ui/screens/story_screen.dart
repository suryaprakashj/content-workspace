import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/file_section.dart';
import 'episode_screen.dart';
import 'text_editor_screen.dart';

class _StoryData {
  _StoryData(this.story, this.account, this.episodes);
  final Story story;
  final Account account;
  final List<Episode> episodes;
}

/// A story folder: main story, episodes, files & references, final assets.
class StoryScreen extends StatelessWidget {
  const StoryScreen({super.key, required this.storyId});
  final String storyId;

  Future<_StoryData?> _load(Repository repo) async {
    final story = await repo.story(storyId);
    if (story == null) return null;
    final account = await repo.account(story.accountId);
    if (account == null) return null;
    return _StoryData(story, account, await repo.episodes(storyId));
  }

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<_StoryData?>(
      deps: [storyId],
      load: _load,
      builder: (context, d) {
        if (d == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(icon: Icons.folder_off_outlined, title: 'This story folder no longer exists'),
          );
        }
        return _StoryView(data: d);
      },
    );
  }
}

class _StoryView extends StatelessWidget {
  const _StoryView({required this.data});
  final _StoryData data;

  Story get story => data.story;
  Account get account => data.account;

  Future<void> _rename(BuildContext context) async {
    final repo = context.read<Repository>();
    final t = await textInputDialog(context, title: 'Rename story folder', label: 'Story title', initial: story.title);
    if (t == null) return;
    story.title = t;
    await repo.saveStory(story);
  }

  Future<void> _delete(BuildContext context) async {
    final repo = context.read<Repository>();
    final ok = await confirmDialog(
      context,
      title: 'Delete "${story.title}"?',
      message: 'The main story, all ${data.episodes.length} episodes and their files will be deleted. '
          'Shared Library files are kept.',
    );
    if (!ok || !context.mounted) return;
    Navigator.of(context).pop();
    await repo.deleteStory(story.id);
  }

  Future<void> _newEpisode(BuildContext context) async {
    final repo = context.read<Repository>();
    final number = await repo.nextEpisodeNumber(story.id);
    if (!context.mounted) return;
    final title = await textInputDialog(context,
        title: 'New episode', label: 'Episode $number title', confirmLabel: 'Create');
    if (title == null) return;
    final e = Episode(id: newId(), storyId: story.id, accountId: account.id, number: number, title: title);
    await repo.saveEpisode(e);
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => EpisodeScreen(episodeId: e.id)));
  }

  void _openMainStory(BuildContext context) {
    final repo = context.read<Repository>();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TextEditorScreen(
        title: 'Main story',
        breadcrumbs: [account.name, story.title],
        initial: story.mainStory,
        hint: 'Write the main story or the complete script…',
        onSave: (text) async {
          story.mainStory = text;
          await repo.saveStory(story);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final mainColumn = <Widget>[
      _MainStoryCard(text: story.mainStory, onOpen: () => _openMainStory(context)),
      SectionHeader(
        'Episodes',
        action: TextButton.icon(
          onPressed: () => _newEpisode(context),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Episode'),
        ),
      ),
      if (data.episodes.isEmpty)
        Panel(
          onTap: () => _newEpisode(context),
          child: Text('No episodes yet. Tap to add the first one.', style: TextStyle(color: mutedColor(context))),
        )
      else
        for (final e in data.episodes) _EpisodeRow(episode: e),
    ];
    final sideColumn = <Widget>[
      FileSection(
        title: 'Files & references',
        subtitle: 'Story-level references',
        owner: FileOwner.story,
        ownerId: story.id,
        accountId: account.id,
        role: FileRole.reference,
      ),
      FileSection(
        title: 'Final assets',
        subtitle: 'Images, thumbnails, videos',
        owner: FileOwner.story,
        ownerId: story.id,
        accountId: account.id,
        role: FileRole.finalAsset,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Breadcrumbs([account.platform.label, account.name, story.title]),
            Text(story.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'rename') _rename(context);
              if (v == 'delete') _delete(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'delete', child: Text('Delete story folder')),
            ],
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth >= 900) {
          final pad = Breakpoints.pagePadding(context);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(pad, 12, pad, 96),
            child: ResponsiveBody(
              maxWidth: 1280,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: _column(mainColumn)),
                  const SizedBox(width: 24),
                  Expanded(flex: 4, child: _column(sideColumn)),
                ],
              ),
            ),
          );
        }
        return ResponsiveScrollPage(children: [...mainColumn, const SizedBox(height: 8), ...sideColumn]);
      }),
    );
  }

  Widget _column(List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            children[i],
          ],
        ],
      );
}

class _MainStoryCard extends StatelessWidget {
  const _MainStoryCard({required this.text, required this.onOpen});
  final String text;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final empty = text.trim().isEmpty;
    return Card(
      color: scheme.inverseSurface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('MAIN STORY',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: scheme.inversePrimary)),
              const SizedBox(height: 8),
              Text(
                empty ? 'Write the main story or the complete script here.' : text,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: scheme.onInverseSurface, height: 1.5),
              ),
              const SizedBox(height: 10),
              Text(empty ? 'Start writing ›' : 'Open full script ›',
                  style: TextStyle(color: scheme.inversePrimary, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({required this.episode});
  final Episode episode;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EpisodeScreen(episodeId: episode.id))),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(episode.numberLabel,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: mutedColor(context))),
          ),
          Expanded(
            child: Text(episode.title,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          StatusChip(episode.status),
        ],
      ),
    );
  }
}
