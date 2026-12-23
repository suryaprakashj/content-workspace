import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import 'account_form_screen.dart';
import 'account_workspace_screen.dart';

/// Lists every YouTube channel or every Instagram account.
class PlatformScreen extends StatefulWidget {
  const PlatformScreen({super.key, required this.platform});
  final SocialPlatform platform;

  @override
  State<PlatformScreen> createState() => _PlatformScreenState();
}

class _PlatformScreenState extends State<PlatformScreen> {
  String _filter = '';

  void _create() => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => AccountFormScreen(platform: widget.platform)));

  @override
  Widget build(BuildContext context) {
    final p = widget.platform;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.label),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: Text(Breakpoints.isCompact(context) ? 'New' : 'New ${p.accountNoun}'),
            ),
          ),
        ],
      ),
      body: RepoBuilder<List<Account>>(
        deps: [p],
        load: (repo) => repo.accounts(platform: p),
        builder: (context, all) {
          final q = _filter.toLowerCase();
          final list = q.isEmpty
              ? all
              : all.where((a) => a.name.toLowerCase().contains(q) || a.handle.toLowerCase().contains(q)).toList();
          return ResponsiveScrollPage(
            children: [
              if (all.length > 3)
                TextField(
                  onChanged: (v) => setState(() => _filter = v.trim()),
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search ${p.accountNounPlural}'),
                ),
              if (all.isEmpty)
                EmptyState(
                  icon: p.icon,
                  title: 'No ${p.label} ${p.accountNounPlural} yet',
                  message: 'Each ${p.accountNoun} gets its own stories, prompts, branding and publishing info.',
                  action: FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add), label: Text('New ${p.accountNoun}')),
                )
              else
                ResponsiveWrapGrid(
                  minItemWidth: 300,
                  children: [for (final a in list) AccountCard(account: a)],
                ),
              if (all.isNotEmpty)
                Text(
                  'Each ${p.accountNoun} is kept separate. Nothing is shared between them unless you link it from the Shared Library.',
                  style: TextStyle(color: mutedColor(context), fontSize: 13, height: 1.45),
                ),
            ],
          );
        },
      ),
    );
  }
}

class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.account});
  final Account account;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    final banner = account.bannerPath ?? account.coverPath;
    final bannerFile = banner == null ? null : File(repo.absolutePath(banner));
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => AccountWorkspaceScreen(accountId: account.id))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 84,
                      child: bannerFile != null && bannerFile.existsSync()
                          ? Image.file(bannerFile, fit: BoxFit.cover, cacheWidth: 900)
                          : DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color.alphaBlend(
                                    account.platform.color.withValues(alpha: 0.22), scheme.surfaceContainerHighest),
                              ),
                            ),
                    ),
                    const SizedBox(height: 34),
                  ],
                ),
                Positioned(left: 16, top: 54, child: AccountAvatar(account: account, size: 60)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(account.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  if (account.handle.isNotEmpty)
                    Text(account.handle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: mutedColor(context))),
                  const SizedBox(height: 10),
                  RepoBuilder<(int, int, int)>(
                    deps: [account.id],
                    placeholder: const SizedBox(height: 18),
                    load: (r) => r.accountCounts(account.id),
                    builder: (context, c) => Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        _Count(c.$1, 'stories'),
                        _Count(c.$2, 'episodes'),
                        _Count(c.$3, 'prompts'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.value, this.label);
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: '$value ', style: const TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: label, style: TextStyle(color: mutedColor(context))),
      ]),
      style: const TextStyle(fontSize: 13),
    );
  }
}
