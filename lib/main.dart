import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/localization/app_strings.dart';
import 'package:vision_player/core/routing/app_router.dart';
import 'package:vision_player/core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.example.vision_player.audio',
    androidNotificationChannelName: 'VisionPlay audio playback',
    androidNotificationOngoing: true,
  );
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const VisionPlayApp(),
    ),
  );
}

class VisionPlayApp extends ConsumerWidget {
  const VisionPlayApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final language = ref.watch(appLanguageProvider);

    return MaterialApp.router(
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
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider)
          ? ThemeMode.light
          : ThemeMode.dark,
      routerConfig: router,
    );
  }
}
