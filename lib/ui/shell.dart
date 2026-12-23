import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/responsive.dart';
import '../data/models.dart';
import 'screens/dashboard_screen.dart';
import 'screens/library_screen.dart';
import 'screens/platform_screen.dart';
import 'screens/settings_screen.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon, this.root);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget root;
}

/// Main frame: bottom bar on phones, navigation rail on tablets and a full
/// sidebar on large screens. Each tab keeps its own page history.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _tabs = [
    _Tab('Home', Icons.dashboard_outlined, Icons.dashboard, DashboardScreen()),
    _Tab('YouTube', Icons.smart_display_outlined, Icons.smart_display, PlatformScreen(platform: SocialPlatform.youtube)),
    _Tab('Instagram', Icons.camera_alt_outlined, Icons.camera_alt, PlatformScreen(platform: SocialPlatform.instagram)),
    _Tab('Library', Icons.folder_outlined, Icons.folder, LibraryScreen()),
    _Tab('Settings', Icons.settings_outlined, Icons.settings, SettingsScreen()),
  ];

  final _navKeys = List.generate(_tabs.length, (_) => GlobalKey<NavigatorState>());
  int _index = 0;

  void _select(int i) {
    if (i == _index) {
      // Tapping the current tab goes back to its first page.
      _navKeys[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() => _index = i);
    }
  }

  void _handleBack() {
    final nav = _navKeys[_index].currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
    } else if (_index != 0) {
      setState(() => _index = 0);
    } else {
      SystemNavigator.pop();
    }
  }

  Widget _stack() {
    return IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < _tabs.length; i++)
          HeroControllerScope.none(
            child: Navigator(
              key: _navKeys[i],
              onGenerateRoute: (settings) => MaterialPageRoute(settings: settings, builder: (_) => _tabs[i].root),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    // Phones in landscape are wide but short: a rail would not fit vertically.
    final compact = width < Breakpoints.compact || size.height < 480;
    final extended = width >= Breakpoints.expanded;
    final scheme = Theme.of(context).colorScheme;

    final body = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: _stack(),
    );

    if (compact) {
      return Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: [
            for (final t in _tabs)
              NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: t.label),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            right: false,
            child: NavigationRail(
              extended: extended,
              minExtendedWidth: 220,
              selectedIndex: _index,
              onDestinationSelected: _select,
              labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: extended
                    ? SizedBox(
                        width: 188,
                        child: Text('Content Workspace',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      )
                    : Icon(Icons.auto_stories, color: scheme.primary),
              ),
              destinations: [
                for (final t in _tabs)
                  NavigationRailDestination(
                    icon: Icon(t.icon),
                    selectedIcon: Icon(t.selectedIcon),
                    label: Text(t.label),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ],
      ),
    );
  }
}
