import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/file_section.dart';
import '../widgets/prompt_list.dart';

/// Shared Resource Library and Global Prompt Library.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: SharedCategory.values.length + 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Library'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final c in SharedCategory.values) Tab(text: c.label),
              const Tab(text: 'Prompts'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            for (final c in SharedCategory.values) _SharedCategoryTab(category: c),
            ResponsiveScrollPage(children: const [
              PromptList(
                scope: PromptScope.global,
                title: 'Global prompt library',
                subtitle: 'Reusable prompts for every account',
                emptyMessage: 'Prompts saved here can be copied into any account or episode.',
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _SharedCategoryTab extends StatelessWidget {
  const _SharedCategoryTab({required this.category});
  final SharedCategory category;

  Future<void> _add(BuildContext context) async {
    final repo = context.read<Repository>();
    final picked = await pickPhoneFiles(type: category == SharedCategory.document ? FileType.any : FileType.image);
    for (final (path, name) in picked) {
      await repo.addSharedFile(category: category, sourcePath: path, name: name);
    }
    if (picked.isNotEmpty && context.mounted) {
      showSnack(context, picked.length == 1 ? 'Added to ${category.label}' : '${picked.length} files added');
    }
  }

  Future<void> _delete(BuildContext context, StoredFile f) async {
    final repo = context.read<Repository>();
    final links = await repo.linkCount(f.id);
    if (!context.mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete "${f.name}"?',
      message: links == 0
          ? 'It will be removed from the Shared Library and this phone.'
          : 'It is linked in $links place${links == 1 ? '' : 's'}. Deleting removes it everywhere.',
    );
    if (ok) await repo.deleteFile(f);
  }

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<List<StoredFile>>(
      deps: [category],
      load: (repo) => repo.sharedFiles(category: category),
      builder: (context, files) => ResponsiveScrollPage(
        children: [
          SectionHeader(
            category.label,
            subtitle: 'Linked into stories and episodes without making copies',
            action: FilledButton.tonalIcon(
              onPressed: () => _add(context),
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            ),
          ),
          if (files.isEmpty)
            EmptyState(
              icon: category.icon,
              title: 'No ${category.label.toLowerCase()} yet',
              message: 'Add files once here and use them in any account.',
            )
          else
            FileGrid(files: files, onDeleteShared: (f) => _delete(context, f)),
        ],
      ),
    );
  }
}
