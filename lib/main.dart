import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/database.dart';
import 'data/repository.dart';
import 'services/app_services.dart';
import 'services/settings_service.dart';
import 'ui/lock_gate.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final settings = await SettingsService.load();
    final db = await AppDatabase.open();
    final repo = Repository(db);
    final services = AppServices(repo: repo, settings: settings);
    runApp(ContentWorkspaceApp(services: services));
  } catch (e) {
    runApp(_StartupError(error: e));
  }
}

class ContentWorkspaceApp extends StatelessWidget {
  const ContentWorkspaceApp({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppServices>.value(value: services),
        ChangeNotifierProvider<Repository>.value(value: services.repo),
        ChangeNotifierProvider<SettingsService>.value(value: services.settings),
      ],
      child: Consumer<SettingsService>(
        builder: (context, settings, _) => MaterialApp(
          title: 'Content Workspace',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: settings.themeMode,
          home: const LockGate(child: AppShell()),
        ),
      ),
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('The app could not start.\n\n$error', textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}
