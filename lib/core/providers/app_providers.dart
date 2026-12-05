import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_player/data/media_repository.dart';
import 'package:vision_player/data/sqlite_media_repository.dart';
import 'package:vision_player/core/localization/app_strings.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

final mediaRepositoryProvider = Provider<MediaRepository>((ref) {
  final repository = SqliteMediaRepository();
  ref.onDispose(() => repository.close());
  return repository;
});

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('SharedPreferences has not been initialized.'),
);

final appLanguageProvider = NotifierProvider<AppLanguage, String>(
  AppLanguage.new,
);

class AppLanguage extends Notifier<String> {
  static const _key = 'app_language';

  @override
  String build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(_key);
    return appLanguages.any((language) => language.code == stored)
        ? stored!
        : 'en';
  }

  Future<void> update(String languageCode) async {
    if (!appLanguages.any((language) => language.code == languageCode)) {
      throw ArgumentError.value(
        languageCode,
        'languageCode',
        'Unsupported language',
      );
    }
    await ref.read(sharedPreferencesProvider).setString(_key, languageCode);
    state = languageCode;
  }
}

final librarySearchProvider = NotifierProvider<LibrarySearch, String>(
  LibrarySearch.new,
);

class LibrarySearch extends Notifier<String> {
  @override
  String build() => '';

  void update(String value) => state = value;
}

final mediaLibraryProvider = FutureProvider<List<MediaItem>>((ref) {
  return ref
      .watch(mediaRepositoryProvider)
      .getLibrary(query: ref.watch(librarySearchProvider));
});

final mediaThumbnailProvider = FutureProvider.family<Uint8List?, String>((
  ref,
  assetId,
) async {
  final asset = await AssetEntity.fromId(assetId);
  return asset?.thumbnailDataWithSize(const ThumbnailSize(480, 270));
});

final recentMediaProvider = FutureProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).getRecent();
});

final favoriteMediaProvider = FutureProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).getFavorites();
});

final streamsProvider = FutureProvider<List<MediaItem>>((ref) {
  return ref.watch(mediaRepositoryProvider).getStreams();
});

final playlistsProvider = FutureProvider<List<Playlist>>((ref) {
  return ref.watch(mediaRepositoryProvider).getPlaylists();
});

final playlistItemsProvider = FutureProvider.family<List<MediaItem>, int>((
  ref,
  playlistId,
) {
  return ref.watch(mediaRepositoryProvider).getPlaylistItems(playlistId);
});

final defaultSpeedProvider = NotifierProvider<DefaultSpeed, double>(
  DefaultSpeed.new,
);

class DefaultSpeed extends Notifier<double> {
  static const _key = 'default_playback_speed';

  @override
  double build() {
    return ref.watch(sharedPreferencesProvider).getDouble(_key) ?? 1.0;
  }

  Future<void> update(double value) async {
    await ref.read(sharedPreferencesProvider).setDouble(_key, value);
    state = value;
  }
}

final gesturesEnabledProvider = NotifierProvider<GesturesEnabled, bool>(
  GesturesEnabled.new,
);

class GesturesEnabled extends Notifier<bool> {
  static const _key = 'player_gestures_enabled';

  @override
  bool build() {
    return ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;
  }

  Future<void> update(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
    state = value;
  }
}

final backgroundAudioEnabledProvider =
    NotifierProvider<BackgroundAudioEnabled, bool>(BackgroundAudioEnabled.new);

class BackgroundAudioEnabled extends Notifier<bool> {
  static const _key = 'background_audio_enabled';

  @override
  bool build() {
    return ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;
  }

  Future<void> update(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
    state = value;
  }
}

final autoPlayNextProvider = NotifierProvider<AutoPlayNext, bool>(
  AutoPlayNext.new,
);

class AutoPlayNext extends Notifier<bool> {
  static const _key = 'auto_play_next';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<void> update(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
    state = value;
  }
}

final keepScreenAwakeProvider = NotifierProvider<KeepScreenAwake, bool>(
  KeepScreenAwake.new,
);

class KeepScreenAwake extends Notifier<bool> {
  static const _key = 'keep_screen_awake';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<void> update(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
    state = value;
  }
}

final seekIntervalProvider = NotifierProvider<SeekInterval, int>(
  SeekInterval.new,
);

class SeekInterval extends Notifier<int> {
  static const _key = 'player_seek_interval_seconds';
  static const supportedIntervals = [5, 10, 15, 30];

  @override
  int build() {
    final saved = ref.watch(sharedPreferencesProvider).getInt(_key);
    return supportedIntervals.contains(saved) ? saved! : 10;
  }

  Future<void> update(int value) async {
    if (!supportedIntervals.contains(value)) {
      throw ArgumentError.value(value, 'value', 'Unsupported seek interval');
    }
    await ref.read(sharedPreferencesProvider).setInt(_key, value);
    state = value;
  }
}

final playerBackgroundImageProvider =
    NotifierProvider<PlayerBackgroundImage, String?>(PlayerBackgroundImage.new);

class PlayerBackgroundImage extends Notifier<String?> {
  static const _key = 'player_background_image';

  @override
  String? build() => ref.watch(sharedPreferencesProvider).getString(_key);

  Future<void> update(String? path) async {
    final preferences = ref.read(sharedPreferencesProvider);
    if (path == null) {
      await preferences.remove(_key);
    } else {
      await preferences.setString(_key, path);
    }
    state = path;
  }
}

final themeModeProvider = NotifierProvider<AppThemeMode, bool>(
  AppThemeMode.new,
);

class AppThemeMode extends Notifier<bool> {
  static const _key = 'light_theme';

  @override
  bool build() {
    return ref.watch(sharedPreferencesProvider).getBool(_key) ?? false;
  }

  Future<void> update(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(_key, value);
    state = value;
  }
}
