import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/config/app_config.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/theme/theme_provider.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/contact_repository.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/services/log.dart';
import 'package:memo_places_mobile/services/offline_sync_service.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/translations/codegen_loader.g.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

void main() async {
  if (AppConfig.isCrashReportingEnabled) {
    await SentryFlutter.init(
      (options) {
        options.dsn = AppConfig.sentryDsn;
        options.environment = 'production';
        // Breadcrumbs come from ApiClient (method/path/status only);
        // never attach request/response bodies.
        options.sendDefaultPii = false;
      },
      appRunner: _run,
    );
  } else {
    await _run();
  }
}

Future<void> _run() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  try {
    await CognitoAuthService.configure();
  } on Exception catch (e) {
    // Auth stays unavailable but the map must still work.
    logError('Amplify configuration failed', error: e, name: 'auth');
  }

  const sessionStore = SessionStore();
  final initialThemeMode = await ThemeProvider.loadSavedMode();
  final initialTextSize = await ThemeProvider.loadSavedTextSize();

  runApp(
    EasyLocalization(
      supportedLocales: const [
        Locale('en'),
        Locale('pl'),
        Locale('de'),
        Locale('ru')
      ],
      assetLoader: const CodegenLoader(),
      path: 'lib/assets/translations',
      fallbackLocale: const Locale('en'),
      // Polish and Russian have more than one plural.
      ignorePluralRules: false,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(
              initialMode: initialThemeMode,
              initialTextSize: initialTextSize,
            ),
          ),
          Provider<SessionStore>.value(value: sessionStore),
          Provider<AuthService>(
            create: (_) => CognitoAuthService(sessionStore),
          ),
          Provider<ApiClient>(
            create: (context) => ApiClient(
              context.read<AuthService>(),
              onUnauthorized: sessionStore.clear,
            ),
          ),
          Provider<AccountRepository>(
            create: (context) => AccountRepository(context.read<ApiClient>()),
          ),
          Provider<CatalogRepository>(
            create: (context) => CatalogRepository(context.read<ApiClient>()),
          ),
          Provider<PlacesRepository>(
            create: (context) => PlacesRepository(
              context.read<ApiClient>(),
              context.read<CatalogRepository>(),
            ),
          ),
          Provider<TrailsRepository>(
            create: (context) => TrailsRepository(
              context.read<ApiClient>(),
              context.read<CatalogRepository>(),
            ),
          ),
          Provider<ForumRepository>(
            create: (context) => ForumRepository(context.read<ApiClient>()),
          ),
          Provider<OfflineSyncService>(
            create: (context) =>
                OfflineSyncService(context.read<PlacesRepository>()),
          ),
          Provider<ContactRepository>(
            create: (context) => ContactRepository(context.read<ApiClient>()),
          ),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: context.watch<ThemeProvider>().themeMode,
      builder: (context, child) {
        final size = context.watch<ThemeProvider>().textSize;
        if (size == TextSize.base) return child!;
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            // On top of the size set in the phone.
            textScaler: TextScaler.linear(
              media.textScaler.scale(14) / 14 * size.scale,
            ),
          ),
          child: child!,
        );
      },
      home: const InternetChecker(),
    );
  }
}
