import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/episode_tile.dart';
import 'account_workspace_screen.dart';
import 'story_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () => setState(() => _query = v.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search stories, episodes, prompts…',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close),
              onPressed: () {
                _controller.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: _query.isEmpty
          ? const EmptyState(icon: Icons.search, title: 'Search everything', message: 'Accounts, stories, episodes and prompts.')
          : RepoBuilder<SearchResults>(
              deps: [_query],
              load: (repo) => repo.search(_query),
              builder: (context, r) {
                if (r.isEmpty) {
                  return EmptyState(icon: Icons.search_off, title: 'No results for "$_query"');
                }
                return ResponsiveScrollPage(
                  spacing: 10,
                  children: [
                    if (r.accounts.isNotEmpty) ...[
                      const SectionHeader('Accounts'),
                      for (final a in r.accounts)
                        Panel(
                          padding: const EdgeInsets.all(12),
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => AccountWorkspaceScreen(accountId: a.id))),
                          child: Row(children: [
                            AccountAvatar(account: a, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('${a.name} · ${a.platform.label}', maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ]),
                        ),
                    ],
                    if (r.stories.isNotEmpty) ...[
                      const SectionHeader('Story folders'),
                      for (final s in r.stories)
                        Panel(
                          padding: const EdgeInsets.all(14),
                          onTap: () =>
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => StoryScreen(storyId: s.id))),
                          child: Row(children: [
                            Icon(Icons.folder_outlined, color: Theme.of(context).colorScheme.primary),
                            const SizedBox(width: 12),
                            Expanded(child: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          ]),
                        ),
                    ],
                    if (r.episodes.isNotEmpty) ...[
                      const SectionHeader('Episodes'),
                      for (final e in r.episodes) EpisodeContextTile(item: e),
                    ],
                    if (r.prompts.isNotEmpty) ...[
                      const SectionHeader('Prompts'),
                      for (final p in r.prompts) _PromptResult(prompt: p),
                    ],
                  ],
                );
              },
            ),
    );
  }
}

class _PromptResult extends StatelessWidget {
  const _PromptResult({required this.prompt});
  final Prompt prompt;

  @override
  Widget build(BuildContext context) {
    final where = switch (prompt.scope) {
      PromptScope.global => 'Global prompt',
      PromptScope.account => 'Account prompt',
      PromptScope.story => 'Story prompt',
      PromptScope.episode => 'Episode prompt',
    };
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(prompt.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(where, style: TextStyle(fontSize: 12, color: mutedColor(context))),
                const SizedBox(height: 4),
                Text(prompt.body, maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy_rounded, size: 20),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: prompt.body));
              if (context.mounted) showSnack(context, 'Prompt copied');
            },
          ),
        ],
      ),
    );
  }
}
