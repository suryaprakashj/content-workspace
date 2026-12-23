import 'package:flutter/material.dart';

import '../../core/responsive.dart';
import '../widgets/common.dart';

/// Full-screen editor for long text such as a main story or a script.
class TextEditorScreen extends StatefulWidget {
  const TextEditorScreen({
    super.key,
    required this.title,
    required this.breadcrumbs,
    required this.initial,
    required this.onSave,
    this.hint = 'Start writing…',
  });

  final String title;
  final List<String> breadcrumbs;
  final String initial;
  final String hint;
  final Future<void> Function(String text) onSave;

  @override
  State<TextEditorScreen> createState() => _TextEditorScreenState();
}

class _TextEditorScreenState extends State<TextEditorScreen> {
  late final _c = TextEditingController(text: widget.initial);
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final dirty = _c.text != widget.initial;
      if (dirty != _dirty) setState(() => _dirty = dirty);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  int get _words => _c.text.trim().isEmpty ? 0 : _c.text.trim().split(RegExp(r'\s+')).length;

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.onSave(_c.text);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _dirty = false;
    });
    Navigator.of(context).pop();
  }

  Future<void> _maybeLeave() async {
    final discard = await confirmDialog(
      context,
      title: 'Discard changes?',
      message: 'Your edits have not been saved.',
      confirmLabel: 'Discard',
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pad = Breakpoints.pagePadding(context);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _maybeLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Breadcrumbs(widget.breadcrumbs),
              Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
          toolbarHeight: 64,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: _saving || !_dirty ? null : _save,
                child: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save'),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ResponsiveBody(
            maxWidth: 860,
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
                    child: TextField(
                      controller: _c,
                      expands: true,
                      maxLines: null,
                      minLines: null,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(fontSize: 16, height: 1.6),
                      decoration: InputDecoration(
                        hintText: widget.hint,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(pad, 6, pad, 10),
                  child: Row(
                    children: [
                      Text('$_words words', style: TextStyle(color: mutedColor(context), fontSize: 12)),
                      const Spacer(),
                      if (_dirty) Text('Unsaved changes', style: TextStyle(color: mutedColor(context), fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
