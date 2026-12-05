import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';
import 'package:vision_player/core/localization/app_strings.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/features/settings/data/player_background_storage.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const List<double> _speeds = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2];
  static const List<int> _seekIntervals = [5, 10, 15, 30];

  Future<void> _choosePlayerBackground(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['bmp', 'gif', 'jpeg', 'jpg', 'png', 'webp'],
    );
    if (result.isEmpty || !context.mounted) return;

    final storage = PlayerBackgroundStorage();
    final previous = ref.read(playerBackgroundImageProvider);
    String? next;
    var settingUpdated = false;
    try {
      next = await storage.save(result.first);
      await ref.read(playerBackgroundImageProvider.notifier).update(next);
      settingUpdated = true;
      await storage.delete(previous);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Player background updated.')),
        );
      }
    } catch (error) {
      if (next != null && !settingUpdated) await storage.delete(next);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save that background: $error')),
        );
      }
    }
  }

  Future<void> _clearPlayerBackground(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final previous = ref.read(playerBackgroundImageProvider);
    try {
      await ref.read(playerBackgroundImageProvider.notifier).update(null);
      await PlayerBackgroundStorage().delete(previous);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not reset the background: $error')),
        );
      }
    }
  }

  Future<void> _clearHistory(BuildContext context, WidgetRef ref) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Clear watch history?'),
            content: const Text(
              'This removes your recent videos and saved resume positions. Your library, favorites, and playlists stay unchanged.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Clear history'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    await ref.read(mediaRepositoryProvider).clearHistory();
    ref.invalidate(recentMediaProvider);
    ref.invalidate(mediaLibraryProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Watch history cleared.')));
    }
  }

  Future<void> _setLanguage(
    BuildContext context,
    WidgetRef ref,
    String languageCode,
  ) async {
    try {
      await ref.read(appLanguageProvider.notifier).update(languageCode);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not change language: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lightTheme = ref.watch(themeModeProvider);
    final gesturesEnabled = ref.watch(gesturesEnabledProvider);
    final backgroundAudioEnabled = ref.watch(backgroundAudioEnabledProvider);
    final autoPlayNext = ref.watch(autoPlayNextProvider);
    final keepScreenAwake = ref.watch(keepScreenAwakeProvider);
    final appBackground = ref.watch(playerBackgroundImageProvider);
    final seekInterval = ref.watch(seekIntervalProvider);
    final speed = ref.watch(defaultSpeedProvider);
    final language = ref.watch(appLanguageProvider);
    String text(AppText value) => appText(language, value);
    final palette = context.palette;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
        children: [
          Text(
            text(AppText.yourExperience),
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.cyan),
          ),
          const SizedBox(height: 8),
          Text(
            text(AppText.settings),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 5),
          Text(
            text(AppText.settingsSubtitle),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 24),
          _SettingsSection(
            title: text(AppText.appearance),
            children: [
              SwitchListTile.adaptive(
                secondary: Icon(
                  lightTheme
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
                title: Text(text(AppText.lightTheme)),
                subtitle: Text(text(AppText.brighterLook)),
                value: lightTheme,
                onChanged: (value) =>
                    ref.read(themeModeProvider.notifier).update(value),
              ),
              ListTile(
                leading: const Icon(Icons.wallpaper_rounded),
                title: Text(text(AppText.appBackground)),
                subtitle: Text(
                  appBackground == null
                      ? text(AppText.chooseAppBackground)
                      : p.basename(appBackground),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (appBackground != null)
                      IconButton(
                        tooltip: 'Reset app background',
                        onPressed: () => _clearPlayerBackground(context, ref),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
                onTap: () => _choosePlayerBackground(context, ref),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    leading: const Icon(Icons.translate_rounded),
                    title: Text(text(AppText.language)),
                    subtitle: Text(text(AppText.languageDescription)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(72, 0, 20, 8),
                    child: DropdownButton<String>(
                      value: language,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final option in appLanguages)
                          DropdownMenuItem(
                            value: option.code,
                            child: Text(
                              option.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          unawaited(_setLanguage(context, ref, value));
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 17),
          _SettingsSection(
            title: text(AppText.playback),
            children: [
              ListTile(
                leading: const Icon(Icons.speed_rounded),
                title: Text(text(AppText.defaultPlaybackSpeed)),
                subtitle: Text(text(AppText.speedUsedWhenVideoStarts)),
                trailing: DropdownButton<double>(
                  value: speed,
                  underline: const SizedBox.shrink(),
                  items: _speeds
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text('$value×'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(defaultSpeedProvider.notifier).update(value);
                    }
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.forward_10_rounded),
                title: Text(text(AppText.seekInterval)),
                subtitle: Text(text(AppText.seekIntervalDescription)),
                trailing: DropdownButton<int>(
                  value: seekInterval,
                  underline: const SizedBox.shrink(),
                  items: _seekIntervals
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text('${value}s'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(seekIntervalProvider.notifier).update(value);
                    }
                  },
                ),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.queue_play_next_rounded),
                title: const Text('Auto-play next video'),
                subtitle: const Text(
                  'Automatically play the next queued video when playback ends',
                ),
                value: autoPlayNext,
                onChanged: (value) =>
                    ref.read(autoPlayNextProvider.notifier).update(value),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.screen_lock_portrait_rounded),
                title: const Text('Keep screen on'),
                subtitle: const Text(
                  'Prevent the screen from sleeping during video playback',
                ),
                value: keepScreenAwake,
                onChanged: (value) =>
                    ref.read(keepScreenAwakeProvider.notifier).update(value),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.gesture_rounded),
                title: Text(text(AppText.playerGestures)),
                subtitle: const Text(
                  'Drag to seek, double-tap to skip, swipe vertically for brightness or volume',
                ),
                value: gesturesEnabled,
                onChanged: (value) =>
                    ref.read(gesturesEnabledProvider.notifier).update(value),
              ),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.headphones_rounded),
                title: Text(text(AppText.backgroundAudio)),
                subtitle: Text(text(AppText.backgroundAudioDescription)),
                value: backgroundAudioEnabled,
                onChanged: (value) => ref
                    .read(backgroundAudioEnabledProvider.notifier)
                    .update(value),
              ),
            ],
          ),
          const SizedBox(height: 17),
          _SettingsSection(
            title: text(AppText.libraryPrivacy),
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(text(AppText.deviceVideoAccess)),
                subtitle: Text(text(AppText.deviceVideoAccessDescription)),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: PhotoManager.openSetting,
              ),
              ListTile(
                leading: const Icon(Icons.history_rounded),
                title: Text(text(AppText.clearWatchHistory)),
                subtitle: Text(text(AppText.clearHistoryDescription)),
                onTap: () => _clearHistory(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(text(AppText.yourPrivacy)),
                subtitle: Text(text(AppText.yourPrivacyDescription)),
                isThreeLine: true,
              ),
            ],
          ),
          const SizedBox(height: 17),
          _SettingsSection(
            title: text(AppText.about),
            children: [
              ListTile(
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: Text(text(AppText.aboutVisionPlay)),
                subtitle: const Text('Your Videos. Your Streams. One Player.'),
                trailing: const Text('1.0.0'),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'VisionPlay',
                  applicationVersion: '1.0.0',
                  applicationLegalese: 'Your Videos. Your Streams. One Player.',
                  children: const [
                    SizedBox(height: 12),
                    Text(
                      'VisionPlay plays local videos and authorized direct MP4 or HLS streams. Your videos remain on your device.',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              text(AppText.builtForWatching),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.textSecondary.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.backgroundSecondary,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 3),
              child: Text(
                title,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: AppColors.cyan),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}
