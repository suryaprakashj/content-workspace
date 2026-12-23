import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/episode_tile.dart';
import 'account_form_screen.dart';
import 'search_screen.dart';

class _DashData {
  _DashData(this.stats, this.recent, this.upcoming, this.accounts);
  final DashboardStats stats;
  final List<EpisodeWithContext> recent;
  final List<EpisodeWithContext> upcoming;
  final List<Account> accounts;
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  SocialPlatform? _platform;
  String? _accountId;

  Future<_DashData> _load(Repository repo) async {
    final accounts = await repo.accounts(platform: _platform);
    // Drop an account filter that no longer matches the platform filter.
    final accountId = accounts.any((a) => a.id == _accountId) ? _accountId : null;
    final stats = await repo.stats(platform: _platform, accountId: accountId);
    final recent = await repo.recentEpisodes(platform: _platform, accountId: accountId, limit: 8);
    final upcoming = await repo.upcoming(platform: _platform, accountId: accountId, limit: 5);
    return _DashData(stats, recent, upcoming, accounts);
  }

  Future<void> _pickAccount(List<Account> accounts) async {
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
              ListTile(
                leading: const Icon(Icons.all_inclusive),
                title: const Text('All accounts'),
                selected: _accountId == null,
                onTap: () => Navigator.pop(ctx, ''),
              ),
              for (final a in accounts)
                ListTile(
                  leading: AccountAvatar(account: a, size: 36),
                  title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(a.platform.label),
                  selected: _accountId == a.id,
                  onTap: () => Navigator.pop(ctx, a.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    setState(() => _accountId = picked.isEmpty ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RepoBuilder<_DashData>(
        deps: [_platform, _accountId],
        load: _load,
        builder: (context, d) {
          final selected = d.accounts.where((a) => a.id == _accountId).toList();
          final accountLabel = selected.isEmpty ? 'All accounts' : selected.first.name;
          final s = d.stats;
          final noAccountsAtAll = s.accounts == 0 && _platform == null;

          return ResponsiveScrollPage(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _platform == null,
                    onSelected: (_) => setState(() => _platform = null),
                  ),
                  for (final p in SocialPlatform.values)
                    ChoiceChip(
                      avatar: Icon(p.icon, size: 18),
                      label: Text(p.label),
                      selected: _platform == p,
                      onSelected: (_) => setState(() {
                        _platform = p;
                        _accountId = null;
                      }),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.person_outline, size: 18),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(accountLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    onPressed: d.accounts.isEmpty ? null : () => _pickAccount(d.accounts),
                  ),
                ],
              ),
              if (noAccountsAtAll) const _Welcome(),
              ResponsiveWrapGrid(
                minItemWidth: 150,
                spacing: 12,
                children: [
                  _StatCard(
                    label: 'Accounts',
                    value: s.accounts,
                    caption: '${s.youtubeAccounts} YouTube · ${s.instagramAccounts} Instagram',
                  ),
                  _StatCard(label: 'Story folders', value: s.stories, caption: 'stories'),
                  _StatCard(label: 'In progress', value: s.inProgress, caption: 'draft, scripting, ready'),
                  _StatCard(label: 'Scheduled', value: s.byStatus[EpisodeStatus.scheduled] ?? 0, caption: 'episodes'),
                  _StatCard(label: 'Published', value: s.byStatus[EpisodeStatus.published] ?? 0, caption: 'episodes'),
                  _StatCard(label: 'Episodes', value: s.episodes, caption: 'in total'),
                ],
              ),
              if (s.episodes > 0) _StatusBar(stats: s),
              if (d.upcoming.isNotEmpty) ...[
                const SectionHeader('Coming up'),
                for (final e in d.upcoming) EpisodeContextTile(item: e, showSchedule: true),
              ],
              const SectionHeader('Recently edited episodes'),
              if (d.recent.isEmpty)
                Panel(
                  child: Text(
                    noAccountsAtAll
                        ? 'Create a channel or account, add a story folder, then add episodes. They will show up here.'
                        : 'No episodes yet for this filter.',
                    style: TextStyle(color: mutedColor(context)),
                  ),
                )
              else
                for (final e in d.recent) EpisodeContextTile(item: e),
            ],
          );
        },
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Panel(
      color: scheme.primaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Welcome to your content workspace',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onPrimaryContainer,
                  )),
          const SizedBox(height: 6),
          Text('Start by adding a YouTube channel or an Instagram account. Everything stays on this phone.',
              style: TextStyle(color: scheme.onPrimaryContainer)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in SocialPlatform.values)
                FilledButton.icon(
                  icon: Icon(p.icon),
                  label: Text('New ${p.label} ${p.accountNoun}'),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => AccountFormScreen(platform: p))),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.caption});
  final String label;
  final int value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: mutedColor(context), fontSize: 13)),
          const SizedBox(height: 6),
          Text('$value', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(caption, style: TextStyle(color: mutedColor(context), fontSize: 12)),
        ],
      ),
    );
  }
}

/// Horizontal bar showing the share of each episode status.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final total = stats.episodes == 0 ? 1 : stats.episodes;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Episodes by status', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  for (final st in EpisodeStatus.values)
                    if ((stats.byStatus[st] ?? 0) > 0)
                      Expanded(
                        flex: max(1, ((stats.byStatus[st]! / total) * 1000).round()),
                        child: Container(color: st.colors(b).$1),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final st in EpisodeStatus.values)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: st.colors(b).$1, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text('${st.label} ${stats.byStatus[st] ?? 0}', style: const TextStyle(fontSize: 13)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
