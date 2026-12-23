import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/episode_tile.dart';
import '../widgets/prompt_list.dart';
import 'account_form_screen.dart';
import 'story_screen.dart';

/// One channel / account: its stories, prompts, branding and publishing info.
class AccountWorkspaceScreen extends StatelessWidget {
  const AccountWorkspaceScreen({super.key, required this.accountId});
  final String accountId;

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<Account?>(
      deps: [accountId],
      load: (repo) => repo.account(accountId),
      builder: (context, account) {
        if (account == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(icon: Icons.person_off_outlined, title: 'This account no longer exists'),
          );
        }
        return _Workspace(account: account);
      },
    );
  }
}

class _Workspace extends StatelessWidget {
  const _Workspace({required this.account});
  final Account account;

  Future<void> _switchAccount(BuildContext context) async {
    final repo = context.read<Repository>();
    final others = await repo.accounts(platform: account.platform);
    if (!context.mounted) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Switch ${account.platform.label} ${account.platform.accountNoun}',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
              for (final a in others)
                ListTile(
                  leading: AccountAvatar(account: a, size: 36),
                  title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: a.handle.isEmpty ? null : Text(a.handle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  selected: a.id == account.id,
                  trailing: a.id == account.id ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(ctx, a.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked == account.id || !context.mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => AccountWorkspaceScreen(accountId: picked)));
  }

  void _edit(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AccountFormScreen(platform: account.platform, existing: account)));

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 68,
          titleSpacing: 0,
          title: Row(
            children: [
              AccountAvatar(account: account, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Breadcrumbs([account.platform.label, account.name]),
                    Text(account.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Switch ${account.platform.accountNoun}',
              icon: const Icon(Icons.swap_vert),
              onPressed: () => _switchAccount(context),
            ),
            IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context)),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [Tab(text: 'Stories'), Tab(text: 'Prompts'), Tab(text: 'Branding'), Tab(text: 'Publishing')],
          ),
        ),
        body: TabBarView(
          children: [
            _StoriesTab(account: account),
            ResponsiveScrollPage(children: [
              PromptList(
                scope: PromptScope.account,
                ownerId: account.id,
                accountId: account.id,
                title: 'Account prompts',
                subtitle: 'Only used in ${account.name}',
              ),
            ]),
            _BrandingTab(account: account, onEdit: () => _edit(context)),
            _PublishingTab(account: account, onEdit: () => _edit(context)),
          ],
        ),
      ),
    );
  }
}

class _StoriesTab extends StatelessWidget {
  const _StoriesTab({required this.account});
  final Account account;

  Future<void> _newStory(BuildContext context) async {
    final repo = context.read<Repository>();
    final title = await textInputDialog(context, title: 'New story folder', label: 'Story title', confirmLabel: 'Create');
    if (title == null) return;
    final s = Story(id: newId(), accountId: account.id, title: title);
    await repo.saveStory(s);
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => StoryScreen(storyId: s.id)));
  }

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<List<Story>>(
      deps: [account.id],
      load: (repo) => repo.stories(account.id),
      builder: (context, stories) => ResponsiveScrollPage(
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () => _newStory(context),
            icon: const Icon(Icons.create_new_folder_outlined),
            label: const Text('New story folder'),
          ),
          if (stories.isEmpty)
            const EmptyState(
              icon: Icons.folder_open_outlined,
              title: 'No story folders yet',
              message: 'A story folder holds the main story, its episodes and all their files.',
            )
          else
            ResponsiveWrapGrid(
              minItemWidth: 320,
              spacing: 10,
              children: [for (final s in stories) _StoryCard(story: s)],
            ),
        ],
      ),
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story});
  final Story story;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Panel(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StoryScreen(storyId: story.id))),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.folder_outlined, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(story.title,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                RepoBuilder<(int, int)>(
                  deps: [story.id],
                  placeholder: const SizedBox(height: 16),
                  load: (r) => r.storyCounts(story.id),
                  builder: (context, c) => Text(
                    '${c.$1} episode${c.$1 == 1 ? '' : 's'} · ${c.$2} file${c.$2 == 1 ? '' : 's'} · edited ${relativeTime(story.updatedAt)}',
                    style: TextStyle(fontSize: 13, color: mutedColor(context)),
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: mutedColor(context)),
        ],
      ),
    );
  }
}

class _BrandingTab extends StatelessWidget {
  const _BrandingTab({required this.account, required this.onEdit});
  final Account account;
  final VoidCallback onEdit;

  Widget _image(BuildContext context, String? rel, String label, {double? aspect, double? size, bool round = false}) {
    final repo = context.read<Repository>();
    final scheme = Theme.of(context).colorScheme;
    final file = rel == null ? null : File(repo.absolutePath(rel));
    final has = file != null && file.existsSync();
    Widget box = Container(
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: has
          ? Image.file(file!, fit: BoxFit.cover, width: double.infinity, height: double.infinity, cacheWidth: 1000)
          : Text(label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
    );
    box = ClipRRect(borderRadius: BorderRadius.circular(round ? 999 : 12), child: box);
    if (size != null) return SizedBox(width: size, height: size, child: box);
    return AspectRatio(aspectRatio: aspect ?? 4, child: box);
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveScrollPage(
      children: [
        SectionHeader('Branding',
            action: TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit'))),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _image(context, account.bannerPath, 'Banner', aspect: 4),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    _image(context, account.avatarPath, 'Profile', size: 72, round: true),
                    const SizedBox(height: 4),
                    const Text('Profile', style: TextStyle(fontSize: 12)),
                  ]),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    _image(context, account.logoPath, 'Logo', size: 72),
                    const SizedBox(height: 4),
                    const Text('Logo', style: TextStyle(fontSize: 12)),
                  ]),
                ],
              ),
              const SizedBox(height: 12),
              _image(context, account.coverPath, 'Cover image', aspect: 16 / 9),
            ],
          ),
        ),
        Panel(child: LabeledText(label: account.platform.bioLabel, value: account.bio)),
        Panel(child: LabeledText(label: 'Branding & content guidelines', value: account.guidelines)),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('HASHTAGS & KEYWORDS',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: mutedColor(context))),
              const SizedBox(height: 6),
              if (account.hashtagList.isEmpty) Text('Not set', style: TextStyle(color: mutedColor(context))),
              if (account.hashtagList.isNotEmpty) TagWrap(account.hashtagList),
            ],
          ),
        ),
      ],
    );
  }
}

class _PublishingTab extends StatelessWidget {
  const _PublishingTab({required this.account, required this.onEdit});
  final Account account;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<List<EpisodeWithContext>>(
      deps: [account.id],
      load: (repo) => repo.upcoming(accountId: account.id, limit: 20),
      builder: (context, upcoming) => ResponsiveScrollPage(
        children: [
          SectionHeader('Default publishing info',
              action: TextButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit'))),
          Panel(child: LabeledText(label: 'Notes', value: account.publishingNotes)),
          const SectionHeader('Scheduled episodes'),
          if (upcoming.isEmpty)
            Panel(
              child: Text('Nothing scheduled. Set a date in an episode\'s Publishing tab.',
                  style: TextStyle(color: mutedColor(context))),
            )
          else
            for (final e in upcoming) EpisodeContextTile(item: e, showSchedule: true),
        ],
      ),
    );
  }
}
