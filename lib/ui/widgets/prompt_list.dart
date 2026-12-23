import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import 'common.dart';

/// Lists prompts of one scope/owner with add, edit, copy and delete.
class PromptList extends StatelessWidget {
  const PromptList({
    super.key,
    required this.scope,
    this.ownerId,
    this.accountId,
    this.title = 'Prompts',
    this.subtitle,
    this.emptyMessage = 'Save prompts you use again and again.',
  });

  final PromptScope scope;
  final String? ownerId;
  final String? accountId;
  final String title;
  final String? subtitle;
  final String emptyMessage;

  Future<void> _edit(BuildContext context, {Prompt? existing}) async {
    final repo = context.read<Repository>();
    final result = await showPromptEditor(context, existing: existing, showDefault: scope == PromptScope.account);
    if (result == null) return;
    final prompt = existing ??
        Prompt(id: newId(), scope: scope, ownerId: ownerId, accountId: accountId, title: result.title, body: result.body);
    prompt
      ..title = result.title
      ..body = result.body
      ..category = result.category
      ..isDefault = result.isDefault;
    await repo.savePrompt(prompt);
  }

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<List<Prompt>>(
      deps: [scope, ownerId],
      load: (repo) => repo.prompts(scope, ownerId: ownerId),
      builder: (context, prompts) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title,
            subtitle: subtitle,
            action: IconButton(
              tooltip: 'New prompt',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => _edit(context),
            ),
          ),
          const SizedBox(height: 10),
          if (prompts.isEmpty)
            Panel(
              onTap: () => _edit(context),
              child: Row(children: [
                Icon(Icons.auto_awesome_outlined, color: mutedColor(context)),
                const SizedBox(width: 12),
                Expanded(child: Text('$emptyMessage Tap to add one.', style: TextStyle(color: mutedColor(context)))),
              ]),
            )
          else
            ResponsiveWrapGrid(
              minItemWidth: 320,
              spacing: 10,
              children: [for (final p in prompts) PromptCard(prompt: p, onEdit: () => _edit(context, existing: p))],
            ),
        ],
      ),
    );
  }
}

class PromptCard extends StatelessWidget {
  const PromptCard({super.key, required this.prompt, required this.onEdit});
  final Prompt prompt;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = [
      if (prompt.isDefault) 'DEFAULT',
      if (prompt.category.trim().isNotEmpty) prompt.category.trim().toUpperCase(),
    ].join(' · ');
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      onTap: onEdit,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(label,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: scheme.primary)),
                  ),
                Text(prompt.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 4),
                Text(prompt.body, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.45)),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                tooltip: 'Copy',
                icon: const Icon(Icons.copy_rounded, size: 20),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: prompt.body));
                  if (context.mounted) showSnack(context, 'Prompt copied');
                },
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: () async {
                  final repo = context.read<Repository>();
                  if (await confirmDialog(context, title: 'Delete prompt?', message: '"${prompt.title}" will be deleted.')) {
                    await repo.deletePrompt(prompt.id);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PromptEditResult {
  PromptEditResult(this.title, this.body, this.category, this.isDefault);
  final String title;
  final String body;
  final String category;
  final bool isDefault;
}

/// Full-screen on phones, a dialog-sized sheet on tablets.
Future<PromptEditResult?> showPromptEditor(BuildContext context, {Prompt? existing, bool showDefault = false}) {
  return Navigator.of(context).push<PromptEditResult>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _PromptEditorPage(existing: existing, showDefault: showDefault),
  ));
}

class _PromptEditorPage extends StatefulWidget {
  const _PromptEditorPage({this.existing, required this.showDefault});
  final Prompt? existing;
  final bool showDefault;

  @override
  State<_PromptEditorPage> createState() => _PromptEditorPageState();
}

class _PromptEditorPageState extends State<_PromptEditorPage> {
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _body = TextEditingController(text: widget.existing?.body ?? '');
  late final _category = TextEditingController(text: widget.existing?.category ?? '');
  late bool _isDefault = widget.existing?.isDefault ?? false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _category.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      showSnack(context, 'Add a title and the prompt text.');
      return;
    }
    Navigator.pop(context, PromptEditResult(_title.text.trim(), _body.text.trim(), _category.text.trim(), _isDefault));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'New prompt' : 'Edit prompt'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(onPressed: _save, child: const Text('Save')),
          ),
        ],
      ),
      body: ResponsiveScrollPage(
        maxWidth: 760,
        bottomPadding: 32,
        children: [
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Thumbnail style'),
          ),
          TextField(
            controller: _category,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Type (optional)', hintText: 'Image, Video, Script, Thumbnail…'),
          ),
          TextField(
            controller: _body,
            minLines: 6,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Prompt', alignLabelWithHint: true),
          ),
          if (widget.showDefault)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Default prompt for this account'),
              subtitle: const Text('Shown first in the list'),
              value: _isDefault,
              onChanged: (v) => setState(() => _isDefault = v),
            ),
        ],
      ),
    );
  }
}
