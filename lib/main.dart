import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/localization/app_strings.dart';
import 'package:vision_player/core/routing/app_router.dart';
import 'package:vision_player/core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _StartupApp());
}

class _StartupApp extends StatefulWidget {
  const _StartupApp();

  @override
  State<_StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<_StartupApp> {
  late final Future<SharedPreferences> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = WidgetsBinding.instance.endOfFrame.then(
      (_) => _initialize(),
    );
  }

  Future<SharedPreferences> _initialize() async {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.example.vision_player.audio',
      androidNotificationChannelName: 'VisionPlay audio playback',
      androidNotificationOngoing: true,
    );
    return SharedPreferences.getInstance();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SharedPreferences>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            home: Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Unable to start VisionPlay: ${snapshot.error}'),
                ),
              ),
            ),
          );
        }

        final preferences = snapshot.data;
        if (preferences != null) {
          return ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(preferences),
            ],
            child: const VisionPlayApp(),
          );
        }

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
        );
      },
    );
  }
}

class VisionPlayApp extends ConsumerWidget {
  const VisionPlayApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final language = ref.watch(appLanguageProvider);
    final backgroundPath = ref.watch(playerBackgroundImageProvider);
    final lightTheme = ref.watch(themeModeProvider);
    final palette = lightTheme ? AppPalette.light : AppPalette.dark;
    final themeMode = lightTheme ? ThemeMode.light : ThemeMode.dark;

    final app = MaterialApp.router(
      title: 'VisionPlay',
      debugShowCheckedModeBanner: false,
      locale: Locale(language == 'om' ? 'en' : language),
      supportedLocales: [
        for (final option in appLanguages)
          if (option.code != 'om') Locale(option.code),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        flutter_localizations.GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: palette.background),
            if (backgroundPath != null && !kIsWeb)
              Positioned.fill(
                child: Opacity(
                  opacity: 0.24,
                  child: Image.file(
                    File(backgroundPath),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        ColoredBox(color: palette.background),
                  ),
                ),
              ),
            child ?? const SizedBox.shrink(),
          ],
        );
      },
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );

    return app;
  }
}
