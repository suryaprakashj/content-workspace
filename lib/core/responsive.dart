import 'package:flutter/material.dart';

/// Width breakpoints (logical pixels). See PROJECT_REQUIREMENTS.md.
class Breakpoints {
  /// Below this: phone layout with a bottom navigation bar.
  static const compact = 600.0;

  /// From this width: extended sidebar navigation.
  static const expanded = 1024.0;

  static bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).width < compact;
  static bool isExpanded(BuildContext context) => MediaQuery.sizeOf(context).width >= expanded;

  /// Horizontal page padding that grows with the screen.
  static double pagePadding(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < 360) return 12;
    if (w < compact) return 16;
    if (w < expanded) return 24;
    return 32;
  }
}

/// Centres page content and limits its width so it never stretches across
/// wide tablets, while keeping comfortable side padding on phones.
class ResponsiveBody extends StatelessWidget {
  const ResponsiveBody({super.key, required this.child, this.maxWidth = 1100});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// A scrollable page: padded, width-limited and safe-area aware.
class ResponsiveScrollPage extends StatelessWidget {
  const ResponsiveScrollPage({
    super.key,
    required this.children,
    this.maxWidth = 1100,
    this.spacing = 16,
    this.bottomPadding = 96,
  });

  final List<Widget> children;
  final double maxWidth;
  final double spacing;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final pad = Breakpoints.pagePadding(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) items.add(SizedBox(height: spacing));
      items.add(children[i]);
    }
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(pad, 12, pad, bottomPadding),
        children: [
          ResponsiveBody(
            maxWidth: maxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: items,
            ),
          ),
        ],
      ),
    );
  }
}

/// A grid whose number of columns grows with the available width.
/// Children size themselves by height (no fixed aspect ratio), so text never
/// gets cut off at large font sizes.
class ResponsiveWrapGrid extends StatelessWidget {
  const ResponsiveWrapGrid({
    super.key,
    required this.children,
    this.minItemWidth = 280,
    this.spacing = 12,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      var columns = ((width + spacing) / (minItemWidth + spacing)).floor();
      if (columns < 1) columns = 1;
      final itemWidth = (width - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final c in children) SizedBox(width: itemWidth, child: c),
        ],
      );
    });
  }
}
