import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/authentication/presentation/providers/auth_providers.dart';
import '../features/maintenance/presentation/providers/maintenance_providers.dart';
import '../l10n/app_localizations.dart';
import 'config/app_config.dart';
import 'localization/app_locale_provider.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class ZayMaxApp extends ConsumerWidget {
  const ZayMaxApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final locale = ref.watch(appLocaleProvider);
    if (session.status == SessionStatus.authenticated) {
      ref.watch(automaticBackupSchedulerProvider);
    }
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: supportedAppLocales,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
