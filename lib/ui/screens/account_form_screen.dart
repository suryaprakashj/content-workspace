import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/file_section.dart';

/// Create or edit a channel / account, including its branding images.
class AccountFormScreen extends StatefulWidget {
  const AccountFormScreen({super.key, required this.platform, this.existing});
  final SocialPlatform platform;
  final Account? existing;

  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

enum _Img { avatar, logo, banner, cover }

class _AccountFormScreenState extends State<AccountFormScreen> {
  late final String _id = widget.existing?.id ?? newId();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _handle = TextEditingController(text: widget.existing?.handle ?? '');
  late final _bio = TextEditingController(text: widget.existing?.bio ?? '');
  late final _guidelines = TextEditingController(text: widget.existing?.guidelines ?? '');
  late final _hashtags = TextEditingController(text: widget.existing?.hashtags ?? '');
  late final _publishing = TextEditingController(text: widget.existing?.publishingNotes ?? '');

  /// Saved relative paths (current state in the database).
  late final Map<_Img, String?> _saved = {
    _Img.avatar: widget.existing?.avatarPath,
    _Img.logo: widget.existing?.logoPath,
    _Img.banner: widget.existing?.bannerPath,
    _Img.cover: widget.existing?.coverPath,
  };

  /// Newly picked absolute paths, not yet copied.
  final Map<_Img, String> _picked = {};

  /// Images the user removed.
  final Set<_Img> _removed = {};

  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _handle, _bio, _guidelines, _hashtags, _publishing]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(_Img which) async {
    final files = await pickPhoneFiles(type: FileType.image);
    if (files.isEmpty) return;
    setState(() {
      _picked[which] = files.first.$1;
      _removed.remove(which);
    });
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showSnack(context, 'Give the ${widget.platform.accountNoun} a name.');
      return;
    }
    setState(() => _saving = true);
    final repo = context.read<Repository>();
    final paths = Map<_Img, String?>.of(_saved);
    for (final which in _Img.values) {
      if (_picked.containsKey(which)) {
        await repo.deleteBrandingImage(_saved[which]);
        paths[which] = await repo.importBrandingImage(_id, _picked[which]!);
      } else if (_removed.contains(which)) {
        await repo.deleteBrandingImage(_saved[which]);
        paths[which] = null;
      }
    }
    final a = widget.existing ?? Account(id: _id, platform: widget.platform, name: _name.text.trim());
    a
      ..name = _name.text.trim()
      ..handle = _handle.text.trim()
      ..bio = _bio.text.trim()
      ..guidelines = _guidelines.text.trim()
      ..hashtags = _hashtags.text.trim()
      ..publishingNotes = _publishing.text.trim()
      ..avatarPath = paths[_Img.avatar]
      ..logoPath = paths[_Img.logo]
      ..bannerPath = paths[_Img.banner]
      ..coverPath = paths[_Img.cover];
    await repo.saveAccount(a);
    if (!mounted) return;
    Navigator.of(context).pop(a.id);
  }

  Future<void> _delete() async {
    final a = widget.existing!;
    final ok = await confirmDialog(
      context,
      title: 'Delete ${a.name}?',
      message: 'All its stories, episodes, prompts and files will be deleted from this phone. '
          'Shared Library files are kept.',
    );
    if (!ok || !mounted) return;
    await context.read<Repository>().deleteAccount(a.id);
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Widget _imageBox(_Img which, String label, {required bool round, required double width, required double height}) {
    final repo = context.read<Repository>();
    final scheme = Theme.of(context).colorScheme;
    String? abs;
    if (_picked.containsKey(which)) {
      abs = _picked[which];
    } else if (!_removed.contains(which) && _saved[which] != null) {
      abs = repo.absolutePath(_saved[which]!);
    }
    final hasImage = abs != null && File(abs).existsSync();
    final radius = BorderRadius.circular(round ? height / 2 : 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _pick(which),
            child: SizedBox(
              width: width,
              height: height,
              child: hasImage
                  ? Image.file(File(abs!), fit: BoxFit.cover, cacheWidth: 900)
                  : Icon(Icons.add_photo_alternate_outlined, color: scheme.onSurfaceVariant),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: width < 120 ? 120 : width,
          child: Row(
            children: [
              Flexible(child: Text(label, style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis)),
              if (hasImage)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove $label',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() {
                    _picked.remove(which);
                    _removed.add(which);
                  }),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.platform;
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit ${p.accountNoun}' : 'New ${p.label} ${p.accountNoun}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(builder: (context, constraints) {
        final pad = Breakpoints.pagePadding(context) * 2;
        final wideWidth = (constraints.maxWidth - pad).clamp(200.0, 720.0);
        return ResponsiveScrollPage(
          maxWidth: 760,
          bottomPadding: 40,
          children: [
            const SectionHeader('Profile'),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: '${p.label} ${p.accountNoun} name *'),
            ),
            TextField(
              controller: _handle,
              decoration: const InputDecoration(labelText: 'Handle', hintText: '@yourhandle'),
            ),
            TextField(
              controller: _bio,
              minLines: 2,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: p.bioLabel, alignLabelWithHint: true),
            ),
            const SectionHeader('Branding images', subtitle: 'Tap a box to choose a picture from your phone.'),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                _imageBox(_Img.avatar, 'Profile picture', round: true, width: 96, height: 96),
                _imageBox(_Img.logo, 'Logo', round: false, width: 96, height: 96),
              ],
            ),
            _imageBox(_Img.banner, p == SocialPlatform.youtube ? 'Channel banner' : 'Banner',
                round: false, width: wideWidth, height: wideWidth / 4),
            _imageBox(_Img.cover, 'Cover image', round: false, width: wideWidth, height: wideWidth * 9 / 16 * 0.6),
            const SectionHeader('Content'),
            TextField(
              controller: _guidelines,
              minLines: 3,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Branding & content guidelines',
                hintText: 'Tone, colours, fonts, do\'s and don\'ts…',
                alignLabelWithHint: true,
              ),
            ),
            TextField(
              controller: _hashtags,
              minLines: 1,
              maxLines: null,
              decoration: const InputDecoration(
                labelText: 'Common hashtags & keywords',
                hintText: '#anime #story fantasy series',
                alignLabelWithHint: true,
              ),
            ),
            TextField(
              controller: _publishing,
              minLines: 2,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Default publishing info',
                hintText: 'Upload day, category, visibility, links to add…',
                alignLabelWithHint: true,
              ),
            ),
            if (editing) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                label: Text('Delete this ${p.accountNoun}'),
              ),
            ],
          ],
        );
      }),
    );
  }
}
