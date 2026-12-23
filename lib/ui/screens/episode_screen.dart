import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/responsive.dart';
import '../../data/models.dart';
import '../../data/repository.dart';
import '../widgets/common.dart';
import '../widgets/file_section.dart';
import '../widgets/prompt_list.dart';
import 'text_editor_screen.dart';

class _EpisodeData {
  _EpisodeData(this.episode, this.story, this.account);
  final Episode episode;
  final Story story;
  final Account account;
}

/// One episode: script, AI prompts, publishing info and files.
class EpisodeScreen extends StatelessWidget {
  const EpisodeScreen({super.key, required this.episodeId});
  final String episodeId;

  Future<_EpisodeData?> _load(Repository repo) async {
    final e = await repo.episode(episodeId);
    if (e == null) return null;
    final s = await repo.story(e.storyId);
    final a = await repo.account(e.accountId);
    if (s == null || a == null) return null;
    return _EpisodeData(e, s, a);
  }

  @override
  Widget build(BuildContext context) {
    return RepoBuilder<_EpisodeData?>(
      deps: [episodeId],
      load: _load,
      builder: (context, d) {
        if (d == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(icon: Icons.movie_filter_outlined, title: 'This episode no longer exists'),
          );
        }
        return _EpisodeView(data: d);
      },
    );
  }
}

class _EpisodeView extends StatelessWidget {
  const _EpisodeView({required this.data});
  final _EpisodeData data;

  Episode get e => data.episode;

  Future<void> _rename(BuildContext context) async {
    final repo = context.read<Repository>();
    final t = await textInputDialog(context, title: 'Rename episode', label: 'Episode title', initial: e.title);
    if (t == null) return;
    e.title = t;
    await repo.saveEpisode(e);
  }

  Future<void> _renumber(BuildContext context) async {
    final repo = context.read<Repository>();
    final t = await textInputDialog(context, title: 'Episode number', label: 'Number', initial: '${e.number}');
    final n = int.tryParse(t ?? '');
    if (n == null || n < 0) return;
    e.number = n;
    await repo.saveEpisode(e);
  }

  Future<void> _delete(BuildContext context) async {
    final repo = context.read<Repository>();
    final ok = await confirmDialog(context,
        title: 'Delete episode ${e.numberLabel}?', message: '"${e.title}", its prompts and files will be deleted.');
    if (!ok || !context.mounted) return;
    Navigator.of(context).pop();
    await repo.deleteEpisode(e.id);
  }

  Future<void> _setStatus(BuildContext context, EpisodeStatus s) async {
    e.status = s;
    await context.read<Repository>().saveEpisode(e);
  }

  @override
  Widget build(BuildContext context) {
    final a = data.account;
    final s = data.story;
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Breadcrumbs([a.name, s.title, 'Ep ${e.numberLabel}']),
              Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
          actions: [
            PopupMenuButton<EpisodeStatus>(
              tooltip: 'Change status',
              onSelected: (st) => _setStatus(context, st),
              itemBuilder: (_) => [
                for (final st in EpisodeStatus.values)
                  PopupMenuItem(value: st, child: Row(children: [StatusChip(st)])),
              ],
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: StatusChip(e.status)),
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'rename') _rename(context);
                if (v == 'number') _renumber(context);
                if (v == 'delete') _delete(context);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'number', child: Text('Change number')),
                PopupMenuItem(value: 'delete', child: Text('Delete episode')),
              ],
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [Tab(text: 'Script'), Tab(text: 'AI prompts'), Tab(text: 'Publishing'), Tab(text: 'Files')],
          ),
        ),
        body: TabBarView(
          children: [
            _ScriptTab(data: data),
            ResponsiveScrollPage(children: [
              PromptList(
                scope: PromptScope.episode,
                ownerId: e.id,
                accountId: a.id,
                title: 'Episode prompts',
                subtitle: 'Image, video and voice prompts for this episode',
                emptyMessage: 'Add the AI generation prompts for this episode.',
              ),
              const SizedBox(height: 8),
              PromptList(
                scope: PromptScope.account,
                ownerId: a.id,
                accountId: a.id,
                title: 'Account prompts',
                subtitle: 'Shared by every episode in ${a.name}',
              ),
            ]),
            _PublishingForm(key: ValueKey('pub-${e.id}'), data: data),
            ResponsiveScrollPage(children: [
              FileSection(
                title: 'Files & references',
                owner: FileOwner.episode,
                ownerId: e.id,
                accountId: a.id,
                role: FileRole.reference,
              ),
              FileSection(
                title: 'Final assets',
                subtitle: 'Thumbnail, final video, images',
                owner: FileOwner.episode,
                ownerId: e.id,
                accountId: a.id,
                role: FileRole.finalAsset,
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _ScriptTab extends StatelessWidget {
  const _ScriptTab({required this.data});
  final _EpisodeData data;

  void _open(BuildContext context) {
    final repo = context.read<Repository>();
    final e = data.episode;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TextEditorScreen(
        title: 'Script · Ep ${e.numberLabel}',
        breadcrumbs: [data.account.name, data.story.title],
        initial: e.script,
        hint: 'Scene 1 —',
        onSave: (text) async {
          e.script = text;
          await repo.saveEpisode(e);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final script = data.episode.script;
    return ResponsiveScrollPage(
      maxWidth: 900,
      children: [
        SectionHeader(
          'Script',
          action: FilledButton.tonalIcon(
            onPressed: () => _open(context),
            icon: const Icon(Icons.edit_note),
            label: Text(script.trim().isEmpty ? 'Write' : 'Edit'),
          ),
        ),
        Panel(
          onTap: script.trim().isEmpty ? () => _open(context) : null,
          child: script.trim().isEmpty
              ? Text('No script yet. Tap to start writing.', style: TextStyle(color: mutedColor(context)))
              : SelectableText(script, style: const TextStyle(fontSize: 15, height: 1.6)),
        ),
        if (script.trim().isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: script));
                if (context.mounted) showSnack(context, 'Script copied');
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy script'),
            ),
          ),
      ],
    );
  }
}

class _PublishingForm extends StatefulWidget {
  const _PublishingForm({super.key, required this.data});
  final _EpisodeData data;

  @override
  State<_PublishingForm> createState() => _PublishingFormState();
}

class _PublishingFormState extends State<_PublishingForm> {
  Episode get e => widget.data.episode;
  Account get a => widget.data.account;

  late final _title = TextEditingController(text: e.pubTitle);
  late final _desc = TextEditingController(text: e.pubDescription);
  late final _tags = TextEditingController(text: e.pubTags);
  late final _url = TextEditingController(text: e.pubUrl);
  late int? _schedule = e.pubSchedule;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _desc, _tags, _url]) {
      c.addListener(_markDirty);
    }
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    for (final c in [_title, _desc, _tags, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final initial = _schedule == null ? now.add(const Duration(days: 1)) : DateTime.fromMillisecondsSinceEpoch(_schedule!);
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return;
    setState(() {
      _schedule = DateTime(date.year, date.month, date.day, time.hour, time.minute).millisecondsSinceEpoch;
      _dirty = true;
    });
  }

  void _addAccountTags() {
    final existing = splitTags(_tags.text).toSet();
    final add = a.hashtagList.where((t) => !existing.contains(t));
    if (add.isEmpty) {
      showSnack(context, a.hashtagList.isEmpty ? 'This account has no saved hashtags.' : 'Already added.');
      return;
    }
    final current = _tags.text.trim();
    _tags.text = [if (current.isNotEmpty) current, ...add].join(' ');
  }

  Future<void> _save() async {
    final repo = context.read<Repository>();
    e
      ..pubTitle = _title.text.trim()
      ..pubDescription = _desc.text.trim()
      ..pubTags = _tags.text.trim()
      ..pubUrl = _url.text.trim()
      ..pubSchedule = _schedule;
    if (_schedule != null && e.status.index < EpisodeStatus.scheduled.index) {
      e.status = EpisodeStatus.scheduled;
    }
    await repo.saveEpisode(e);
    if (!mounted) return;
    setState(() => _dirty = false);
    showSnack(context, 'Publishing info saved');
  }

  @override
  Widget build(BuildContext context) {
    final p = a.platform;
    final scheduleText = _schedule == null
        ? 'Not scheduled'
        : DateFormat('EEE, d MMM y · h:mm a').format(DateTime.fromMillisecondsSinceEpoch(_schedule!));
    return ResponsiveScrollPage(
      maxWidth: 820,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: p.color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${p.label.toUpperCase()} PUBLISHING',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: mutedColor(context))),
            ),
          ],
        ),
        if (p == SocialPlatform.youtube)
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Video title'),
          ),
        TextField(
          controller: _desc,
          minLines: 3,
          maxLines: null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: p.descriptionLabel, alignLabelWithHint: true),
        ),
        TextField(
          controller: _tags,
          minLines: 1,
          maxLines: null,
          decoration: InputDecoration(
            labelText: p == SocialPlatform.youtube ? 'Tags & hashtags' : 'Hashtags',
            alignLabelWithHint: true,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _addAccountTags,
            icon: const Icon(Icons.tag, size: 18),
            label: const Text('Add account hashtags'),
          ),
        ),
        Panel(
          onTap: _pickSchedule,
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.event_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Schedule', style: TextStyle(fontSize: 12, color: mutedColor(context))),
                    Text(scheduleText, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              if (_schedule != null)
                IconButton(
                  tooltip: 'Clear schedule',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _schedule = null;
                    _dirty = true;
                  }),
                ),
            ],
          ),
        ),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(labelText: 'Link after publishing', hintText: p == SocialPlatform.youtube ? 'https://youtu.be/…' : 'https://instagram.com/p/…'),
        ),
        if (a.publishingNotes.trim().isNotEmpty)
          Panel(child: LabeledText(label: 'Account defaults', value: a.publishingNotes)),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: _dirty ? _save : null,
          icon: const Icon(Icons.check),
          label: Text(_dirty ? 'Save publishing info' : 'Saved'),
        ),
      ],
    );
  }
}
