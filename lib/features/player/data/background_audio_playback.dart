import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart' as background;
import 'package:vision_player/features/library/domain/media_item.dart'
    as vision;

class BackgroundAudioPlayback {
  BackgroundAudioPlayback._();

  static final instance = BackgroundAudioPlayback._();

  final AudioPlayer player = AudioPlayer();
  StreamSubscription<Duration>? _progressSubscription;

  Future<void> start({
    required vision.MediaItem media,
    required Uri source,
    required Duration position,
    required Future<void> Function(Duration position, Duration duration)
    onProgress,
    required void Function(Object error) onError,
  }) async {
    await _progressSubscription?.cancel();
    await player.setAudioSource(
      AudioSource.uri(
        source,
        tag: background.MediaItem(
          id: media.id,
          title: media.title,
          album: 'VisionPlay',
          duration: Duration(milliseconds: media.durationMs),
        ),
      ),
    );
    if (position > Duration.zero) {
      await player.seek(position);
    }
    var lastSavedPosition = player.position.inMilliseconds;
    _progressSubscription = player.positionStream.listen((currentPosition) {
      if (currentPosition.inMilliseconds < lastSavedPosition) {
        lastSavedPosition = currentPosition.inMilliseconds;
        return;
      }
      if (currentPosition.inMilliseconds - lastSavedPosition < 8000) return;
      lastSavedPosition = currentPosition.inMilliseconds;
      unawaited(
        _persistProgress(
          position: currentPosition,
          duration: player.duration ?? Duration.zero,
          onProgress: onProgress,
          onError: onError,
        ),
      );
    });
    unawaited(player.play());
  }

  Future<void> stop() async {
    await _progressSubscription?.cancel();
    _progressSubscription = null;
    await player.stop();
  }

  Future<void> _persistProgress({
    required Duration position,
    required Duration duration,
    required Future<void> Function(Duration position, Duration duration)
    onProgress,
    required void Function(Object error) onError,
  }) async {
    try {
      await onProgress(position, duration);
    } catch (error) {
      onError(error);
    }
  }
}
