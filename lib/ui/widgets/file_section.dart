import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import 'common.dart';

/// Picks files from the phone. Returns (path, name) pairs.
Future<List<(String, String)>> pickPhoneFiles({FileType type = FileType.any}) async {
  final res = await FilePicker.platform.pickFiles(allowMultiple: true, type: type);
  if (res == null) return const [];
  return [
    for (final f in res.files)
      if (f.path != null) (f.path!, f.name),
  ];
}

Future<void> openStoredFile(BuildContext context, StoredFile f) async {
  final repo = context.read<Repository>();
  final res = await OpenFilex.open(repo.absolutePath(f.relPath));
  if (res.type != ResultType.done && context.mounted) {
    showSnack(context, 'No app on this phone can open this file (${res.message}).');
  }
}

/// A titled grid of files for a story or episode: its own files plus files
/// linked from the Shared Library.
class FileSection extends StatelessWidget {
  const FileSection({
    super.key,
    required this.title,
    required this.owner,
    required this.ownerId,
    required this.accountId,
    required this.role,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final FileOwner owner;
  final String ownerId;
  final String accountId;
  final FileRole role;

  Future<void> _addFromPhone(BuildContext context) async {
    final repo = context.read<Repository>();
    final picked = await pickPhoneFiles();
    for (final (path, name) in picked) {
      await repo.addFile(
          owner: owner, ownerId: ownerId, accountId: accountId, role: role, sourcePath: path, name: name);
    }
    if (picked.isNotEmpty && context.mounted) {
      showSnack(context, picked.length == 1 ? 'File added' : '${picked.length} files added');
    }
  }

  Future<void> _linkShared(BuildContext context) async {
    final repo = context.read<Repository>();
    final chosen = await showModalBottomSheet<StoredFile>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const SharedFilePickerSheet(),
    );
    if (chosen == null) return;
    await repo.linkShared(owner: owner, ownerId: ownerId, accountId: accountId, fileId: chosen.id, role: role);
    if (context.mounted) showSnack(context, 'Linked "${chosen.name}" from the Shared Library');
  }

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<List<StoredFile>>(
      deps: [owner, ownerId, role],
      load: (repo) => repo.files(owner, ownerId, role),
      builder: (context, files) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title,
              subtitle: subtitle,
              action: PopupMenuButton<String>(
                tooltip: 'Add',
                icon: const Icon(Icons.add_circle_outline),
                onSelected: (v) {
                  if (v == 'phone') _addFromPhone(context);
                  if (v == 'shared') _linkShared(context);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'phone', child: ListTile(leading: Icon(Icons.upload_file), title: Text('Add from phone'))),
                  PopupMenuItem(
                      value: 'shared', child: ListTile(leading: Icon(Icons.link), title: Text('Link from Shared Library'))),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (files.isEmpty)
              Panel(
                onTap: () => _addFromPhone(context),
                child: Row(
                  children: [
                    Icon(Icons.add_photo_alternate_outlined, color: mutedColor(context)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('No files yet. Tap to add images, videos or documents.',
                          style: TextStyle(color: mutedColor(context))),
                    ),
                  ],
                ),
              )
            else
              FileGrid(files: files),
          ],
        );
      },
    );
  }
}

/// Square tiles in a grid whose column count follows the width.
class FileGrid extends StatelessWidget {
  const FileGrid({super.key, required this.files, this.onDeleteShared});
  final List<StoredFile> files;

  /// Used in the Shared Library, where deleting removes the original.
  final Future<void> Function(StoredFile f)? onDeleteShared;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 170,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.82,
      ),
      itemCount: files.length,
      itemBuilder: (context, i) => FileTile(file: files[i], onDeleteShared: onDeleteShared),
    );
  }
}

class FileTile extends StatelessWidget {
  const FileTile({super.key, required this.file, this.onDeleteShared});
  final StoredFile file;
  final Future<void> Function(StoredFile f)? onDeleteShared;

  Future<void> _actions(BuildContext context) async {
    final repo = context.read<Repository>();
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(file.name, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(file.isLinked ? 'Linked from Shared Library · ${formatBytes(file.size)}' : formatBytes(file.size)),
            ),
            const Divider(),
            ListTile(leading: const Icon(Icons.open_in_new), title: const Text('Open'), onTap: () => Navigator.pop(ctx, 'open')),
            if (!file.isLinked)
              ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Rename'), onTap: () => Navigator.pop(ctx, 'rename')),
            if (file.isLinked)
              ListTile(
                  leading: const Icon(Icons.link_off),
                  title: const Text('Remove link'),
                  subtitle: const Text('The original stays in the Shared Library'),
                  onTap: () => Navigator.pop(ctx, 'unlink'))
            else
              ListTile(
                  leading: Icon(Icons.delete_outline, color: Theme.of(ctx).colorScheme.error),
                  title: Text('Delete', style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                  onTap: () => Navigator.pop(ctx, 'delete')),
          ],
        ),
      ),
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case 'open':
        await openStoredFile(context, file);
      case 'rename':
        final name = await textInputDialog(context, title: 'Rename file', initial: file.name);
        if (name != null) await repo.renameFile(file.id, name);
      case 'unlink':
        await repo.unlink(file.linkId!);
      case 'delete':
        if (onDeleteShared != null) {
          await onDeleteShared!(file);
        } else if (await confirmDialog(context, title: 'Delete file?', message: '"${file.name}" will be removed from this phone.')) {
          await repo.deleteFile(file);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    final scheme = Theme.of(context).colorScheme;
    final abs = repo.absolutePath(file.relPath);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openStoredFile(context, file),
        onLongPress: () => _actions(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (file.isImage)
                    Image.file(File(abs), fit: BoxFit.cover, cacheWidth: 400,
                        errorBuilder: (_, __, ___) => _IconFill(icon: file.icon))
                  else
                    _IconFill(icon: file.icon),
                  if (file.isLinked)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(6)),
                        child: Icon(Icons.link, size: 14, color: scheme.onPrimary),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 2, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(file.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      tooltip: 'More',
                      onPressed: () => _actions(context),
                      icon: const Icon(Icons.more_vert),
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

class _IconFill extends StatelessWidget {
  const _IconFill({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(icon, size: 36, color: scheme.onSurfaceVariant),
    );
  }
}

/// Bottom sheet listing Shared Library files; returns the chosen one.
class SharedFilePickerSheet extends StatefulWidget {
  const SharedFilePickerSheet({super.key});

  @override
  State<SharedFilePickerSheet> createState() => _SharedFilePickerSheetState();
}

class _SharedFilePickerSheetState extends State<SharedFilePickerSheet> {
  SharedCategory? _category;

  @override
  Widget build(BuildContext context) {
    final pad = Breakpoints.pagePadding(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, controller) => Padding(
        padding: EdgeInsets.symmetric(horizontal: pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Link from Shared Library',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('The file is linked, not copied.', style: TextStyle(color: mutedColor(context))),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(label: const Text('All'), selected: _category == null, onSelected: (_) => setState(() => _category = null)),
                  for (final c in SharedCategory.values) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(label: Text(c.label), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: RepoBuilder<List<StoredFile>>(
                deps: [_category],
                load: (repo) => repo.sharedFiles(category: _category),
                builder: (context, files) {
                  if (files.isEmpty) {
                    return ListView(controller: controller, children: const [
                      EmptyState(
                        icon: Icons.folder_open_outlined,
                        title: 'Nothing here yet',
                        message: 'Add characters, images, backgrounds and documents in the Library tab.',
                      ),
                    ]);
                  }
                  final repo = context.read<Repository>();
                  return ListView.separated(
                    controller: controller,
                    itemCount: files.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, i) {
                      final f = files[i];
                      return Card(
                        child: ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: f.isImage
                                  ? Image.file(File(repo.absolutePath(f.relPath)), fit: BoxFit.cover, cacheWidth: 150,
                                      errorBuilder: (_, __, ___) => _IconFill(icon: f.icon))
                                  : _IconFill(icon: f.icon),
                            ),
                          ),
                          title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(f.category?.label ?? ''),
                          onTap: () => Navigator.pop(context, f),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
