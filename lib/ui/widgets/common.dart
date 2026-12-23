import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/repository.dart';

/// Loads data from the repository and reloads it whenever the repository
/// changes, keeping the previous result on screen while reloading.
class RepoBuilder<T> extends StatefulWidget {
  const RepoBuilder({super.key, required this.load, required this.builder, this.deps = const [], this.placeholder});

  final Future<T> Function(Repository repo) load;
  final Widget Function(BuildContext context, T data) builder;

  /// Extra values that force a reload when they change (e.g. a filter).
  final List<Object?> deps;

  /// Shown during the first load; a spinner by default.
  final Widget? placeholder;

  @override
  State<RepoBuilder<T>> createState() => _RepoBuilderState<T>();
}

class _RepoBuilderState<T> extends State<RepoBuilder<T>> {
  Future<T>? _future;
  int _rev = -1;
  List<Object?> _deps = const [];
  T? _last;
  bool _hasLast = false;

  bool _sameDeps(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<Repository>();
    if (_future == null || _rev != repo.revision || !_sameDeps(_deps, widget.deps)) {
      _rev = repo.revision;
      _deps = List.of(widget.deps);
      _future = widget.load(repo);
    }
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Something went wrong: ${snap.error}', textAlign: TextAlign.center),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.done) {
          _last = snap.data;
          _hasLast = true;
          return widget.builder(context, snap.data as T);
        }
        if (_hasLast) return widget.builder(context, _last as T);
        if (widget.placeholder != null) return widget.placeholder!;
        return const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
      },
    );
  }
}

/// Coloured pill showing an episode's status.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final EpisodeStatus status;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = status.colors(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(status.label,
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600), maxLines: 1),
    );
  }
}

/// Small coloured tag naming a platform.
class PlatformTag extends StatelessWidget {
  const PlatformTag(this.platform, {super.key});
  final SocialPlatform platform;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: platform.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(platform.icon, size: 20, color: platform.color),
    );
  }
}

/// Round account picture, or initials on the platform colour.
class AccountAvatar extends StatelessWidget {
  const AccountAvatar({super.key, required this.account, this.size = 48});
  final Account account;
  final double size;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repository>();
    final path = account.avatarPath ?? account.logoPath;
    final file = path == null ? null : File(repo.absolutePath(path));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: account.platform.color,
        border: size > 48 ? Border.all(color: Theme.of(context).colorScheme.surface, width: 3) : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: file != null && file.existsSync()
          ? Image.file(file, width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 3).round())
          : Text(
              account.initials,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.36),
            ),
    );
  }
}

/// "YouTube › Anime Tales › The Last Ronin" — wraps on narrow screens.
class Breadcrumbs extends StatelessWidget {
  const Breadcrumbs(this.parts, {super.key});
  final List<String> parts;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      final last = i == parts.length - 1;
      spans.add(TextSpan(
        text: parts[i],
        style: TextStyle(
          color: last ? Theme.of(context).colorScheme.onSurface : muted,
          fontWeight: last ? FontWeight.w600 : FontWeight.w400,
        ),
      ));
      if (!last) spans.add(TextSpan(text: '  ›  ', style: TextStyle(color: muted)));
    }
    return Text.rich(TextSpan(children: spans), style: const TextStyle(fontSize: 13));
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!,
                      style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
            ],
          ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

/// A bordered card with padding; the app's basic surface.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Label above a value, used in read-only detail panels.
class LabeledText extends StatelessWidget {
  const LabeledText({super.key, required this.label, required this.value, this.placeholder = 'Not set'});
  final String label;
  final String value;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: scheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(
          value.trim().isEmpty ? placeholder : value,
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: value.trim().isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class TagWrap extends StatelessWidget {
  const TagWrap(this.tags, {super.key});
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in tags)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(t, style: const TextStyle(fontSize: 13)),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- dialogs

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
  bool destructive = true,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Asks for one line of text. Returns null if cancelled.
Future<String?> textInputDialog(
  BuildContext context, {
  required String title,
  String label = 'Name',
  String initial = '',
  String confirmLabel = 'Save',
  bool obscure = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _TextInputDialog(
      title: title,
      label: label,
      initial: initial,
      confirmLabel: confirmLabel,
      obscure: obscure,
    ),
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.confirmLabel,
    required this.obscure,
  });
  final String title, label, initial, confirmLabel;
  final bool obscure;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _c.text.trim();
    if (v.isEmpty) return;
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        obscureText: widget.obscure,
        textCapitalization: widget.obscure ? TextCapitalization.none : TextCapitalization.sentences,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String relativeTime(int ms) {
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes} min ago';
  if (d.inDays < 1) return '${d.inHours} h ago';
  if (d.inDays == 1) return 'yesterday';
  if (d.inDays < 30) return '${d.inDays} days ago';
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${t.day}/${t.month}/${t.year}';
}

/// Theme-aware muted text colour.
Color mutedColor(BuildContext context) => Theme.of(context).colorScheme.onSurfaceVariant;

/// Border colour helper re-exported for screens.
Color borderColor(BuildContext context) => AppTheme.borderOf(context);
