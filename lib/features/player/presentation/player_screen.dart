import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show ImageByteFormat;

import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:video_player/video_player.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/features/library/data/photo_library_service.dart';
import 'package:vision_player/features/library/data/media_share_service.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/library/presentation/media_artwork.dart';
import 'package:vision_player/features/player/data/background_audio_playback.dart';
import 'package:vision_player/features/player/domain/player_seek.dart';
import 'package:vision_player/features/player/domain/player_route_args.dart';
import 'package:vision_player/features/player/domain/trim_route_args.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({
    required this.media,
    this.queue,
    this.startInAudioOnly = false,
    super.key,
  });

  final MediaItem media;
  final List<MediaItem>? queue;
  final bool startInAudioOnly;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  AudioPlayer? _audioPlayer;
  StreamSubscription<Duration>? _audioPositionSubscription;
  StreamSubscription<PlayerState>? _audioStateSubscription;
  StreamSubscription<PlayerException>? _audioErrorSubscription;
  Timer? _hideControlsTimer;
  Timer? _playButtonTapTimer;
  bool _controlsVisible = true;
  bool _locked = false;
  bool _fullscreen = false;
  bool _audioOnlyMode = false;
  bool _muted = false;
  bool _completionHandled = false;
  bool _isNavigatingToNext = false;
  bool _seeking = false;
  bool _showBrightness = false;
  bool _showVolume = false;
  BoxFit _videoFit = BoxFit.contain;
  bool _captionsEnabled = true;
  double _captionSize = 20;
  double _captionOffset = 0;
  double _gestureValue = 0.5;
  double? _tapX;
  double _horizontalDragDistance = 0;
  Duration _seekOrigin = Duration.zero;
  Duration _seekPreview = Duration.zero;
  Duration _audioPosition = Duration.zero;
  Duration _audioDuration = Duration.zero;
  bool _verticalGestureOnLeft = false;
  final GlobalKey _captureBoundaryKey = GlobalKey();
  int _lastSavedPositionMs = -1;
  String? _subtitleContents;
  String? _subtitleError;
  String? _loadError;
  late Future<void> _queueReady;
  late bool _startInAudioOnly;
  int? _queueSession;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startInAudioOnly = widget.startInAudioOnly;
    if (widget.queue == null) {
      _queueReady = _loadPlaybackQueue();
    } else {
      PlaybackQueue.instance.setQueue(widget.queue!, widget.media);
      _queueSession = PlaybackQueue.instance.beginPlaybackSession();
      _queueReady = Future<void>.value();
    }
    if (ref.read(keepScreenAwakeProvider)) {
      unawaited(WakelockPlus.enable());
    }
    final backgroundPlayer = BackgroundAudioPlayback.instance.player;
    if (backgroundPlayer.playing) {
      unawaited(BackgroundAudioPlayback.instance.stop());
    }
    _initializePlayer();
    _scheduleControlsHide();
  }

  Future<void> _initializePlayer({Duration? startPosition}) async {
    try {
      VideoPlayerController controller;
      final captions = _subtitleContents == null
          ? null
          : Future<ClosedCaptionFile>.value(_parseCaptions(_subtitleContents!));
      if (widget.media.kind == MediaKind.device) {
        final asset = await PhotoLibraryService().assetFor(widget.media);
        final file = await asset?.file;
        if (file == null) {
          throw StateError(
            'This video is no longer available. Refresh your library and try again.',
          );
        }
        controller = VideoPlayerController.file(
          file,
          closedCaptionFile: captions,
        );
      } else if (widget.media.kind == MediaKind.file) {
        final file = File(widget.media.source);
        if (!await file.exists()) {
          throw StateError(
            'This file is no longer available. Import it again to play it.',
          );
        }
        controller = VideoPlayerController.file(
          file,
          closedCaptionFile: captions,
        );
      } else {
        controller = VideoPlayerController.networkUrl(
          Uri.parse(widget.media.source),
          closedCaptionFile: captions,
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
        );
      }

      _controller = controller;
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.addListener(_onPlayerChanged);
      final startAt = startPosition?.inMilliseconds ?? widget.media.positionMs;
      if (startAt > 0 && startAt < controller.value.duration.inMilliseconds) {
        await controller.seekTo(Duration(milliseconds: startAt));
      }
      await controller.setPlaybackSpeed(ref.read(defaultSpeedProvider));
      await controller.play();
      await ref
          .read(mediaRepositoryProvider)
          .upsertMedia(
            widget.media.copyWith(
              durationMs: controller.value.duration.inMilliseconds,
            ),
          );
      await _saveProgress();
      _scheduleControlsHide();
      if (mounted) setState(() {});
      if (_startInAudioOnly && mounted) {
        _startInAudioOnly = false;
        await _toggleAudioOnly();
      }
    } catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    }
  }

  Future<void> _loadPlaybackQueue() async {
    final repository = ref.read(mediaRepositoryProvider);
    final items = widget.media.kind == MediaKind.stream
        ? await repository.getStreams()
        : await repository.getLibrary();
    if (!mounted) return;
    PlaybackQueue.instance.setQueue(items, widget.media);
    _queueSession = PlaybackQueue.instance.beginPlaybackSession();
    if (ref.read(keepScreenAwakeProvider)) {
      unawaited(WakelockPlus.enable());
    }
  }

  Future<void> _playNextVideo({bool automatic = false}) async {
    if (_isNavigatingToNext) return;
    _isNavigatingToNext = true;
    try {
      await _queueReady;
      await _saveProgress();
      final next = PlaybackQueue.instance.nextAfterCurrent();
      if (next == null) {
        if (!automatic) {
          _showToast('No next video. Use the video menu to queue one.');
        }
        return;
      }
      if (!mounted) return;
      context.pushReplacement(
        '/player',
        extra: PlayerRouteArguments(
          media: next,
          queue: PlaybackQueue.instance.items,
          startInAudioOnly: _audioOnlyMode,
        ),
      );
    } catch (error) {
      if (mounted) _showToast('Could not play next video: $error');
    } finally {
      _isNavigatingToNext = false;
    }
  }

  Future<void> _playPreviousVideo() async {
    if (_currentPosition > const Duration(seconds: 3)) {
      await _seekTo(Duration.zero);
      return;
    }
    await _queueReady;
    final previous = PlaybackQueue.instance.previousBeforeCurrent();
    if (previous == null) {
      await _seekTo(Duration.zero);
      return;
    }
    await _saveProgress();
    if (!mounted) return;
    context.pushReplacement(
      '/player',
      extra: PlayerRouteArguments(
        media: previous,
        queue: PlaybackQueue.instance.items,
        startInAudioOnly: _audioOnlyMode,
      ),
    );
  }

  ClosedCaptionFile _parseCaptions(String contents) {
    if (contents.trimLeft().startsWith('WEBVTT')) {
      return _WebVttCaptionFile(contents);
    }
    return SubRipCaptionFile(contents);
  }

  void _onPlayerChanged() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final position = controller.value.position.inMilliseconds;
    if (position - _lastSavedPositionMs >= 8000) {
      _lastSavedPositionMs = position;
      unawaited(_saveProgress());
    }
    if (controller.value.isCompleted) {
      _handlePlaybackCompleted();
    } else {
      _completionHandled = false;
    }
    if (mounted) setState(() {});
  }

  void _handlePlaybackCompleted() {
    if (_completionHandled) return;
    _completionHandled = true;
    _showControls();
    if (ref.read(autoPlayNextProvider)) {
      unawaited(_playNextVideo(automatic: true));
    }
  }

  void _onAudioPositionChanged(Duration position) {
    _audioPosition = position;
    if (mounted) setState(() {});
  }

  Future<void> _saveProgress({
    Duration? positionOverride,
    Duration? durationOverride,
  }) async {
    late final Duration position;
    late final Duration duration;
    if (_audioOnlyMode && _audioPlayer != null) {
      position = positionOverride ?? _audioPlayer!.position;
      duration = durationOverride ?? _audioPlayer!.duration ?? _audioDuration;
    } else {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) return;
      position = positionOverride ?? controller.value.position;
      duration = durationOverride ?? controller.value.duration;
    }
    final repository = ref.read(mediaRepositoryProvider);
    await repository.savePlayback(
      widget.media.id,
      position.inMilliseconds,
      duration.inMilliseconds,
    );
    if (mounted) {
      ref.invalidate(recentMediaProvider);
      ref.invalidate(mediaLibraryProvider);
    }
  }

  void _scheduleControlsHide() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && !_locked && _isPlaying) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _showControls() {
    if (!_controlsVisible && mounted) {
      setState(() => _controlsVisible = true);
    }
    _scheduleControlsHide();
  }

  Future<void> _togglePlay() async {
    if (_audioOnlyMode) {
      final player = _audioPlayer;
      if (player == null) return;
      if (player.playing) {
        await player.pause();
        await _saveProgress();
        _hideControlsTimer?.cancel();
      } else {
        unawaited(player.play());
        _scheduleControlsHide();
      }
      if (mounted) setState(() => _controlsVisible = true);
      return;
    }
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
      _hideControlsTimer?.cancel();
      await _saveProgress();
      if (mounted) setState(() => _controlsVisible = true);
    } else {
      await controller.play();
      _scheduleControlsHide();
    }
  }

  void _handlePlayButtonTap() {
    final pendingTap = _playButtonTapTimer;
    if (pendingTap != null && pendingTap.isActive) {
      pendingTap.cancel();
      _playButtonTapTimer = null;
      unawaited(_togglePlay());
      return;
    }
    _playButtonTapTimer = Timer(const Duration(milliseconds: 280), () {
      _playButtonTapTimer = null;
      if (mounted) unawaited(_togglePlay());
    });
  }

  Future<void> _seekBy(int seconds) async {
    await _seekTo(_currentPosition + Duration(seconds: seconds));
  }

  Future<void> _seekTo(Duration target) async {
    final duration = _currentDuration;
    if (duration <= Duration.zero) return;
    final bounded = Duration(
      milliseconds: target.inMilliseconds.clamp(0, duration.inMilliseconds),
    );
    if (_audioOnlyMode) {
      await _audioPlayer?.seek(bounded);
    } else {
      await _controller?.seekTo(bounded);
    }
    _showControls();
  }

  Duration get _currentPosition => _audioOnlyMode
      ? (_audioPlayer?.position ?? _audioPosition)
      : (_controller?.value.position ?? Duration.zero);

  Duration get _currentDuration => _audioOnlyMode
      ? (_audioPlayer?.duration ?? _audioDuration)
      : (_controller?.value.duration ?? Duration.zero);

  bool get _isPlaying => _audioOnlyMode
      ? (_audioPlayer?.playing ?? false)
      : (_controller?.value.isPlaying ?? false);

  Future<void> _setSpeed(double speed) async {
    if (_audioOnlyMode) {
      await _audioPlayer?.setSpeed(speed);
    } else {
      await _controller?.setPlaybackSpeed(speed);
    }
    if (mounted) _showToast('$speed× speed');
  }

  void _beginHorizontalSeek(DragStartDetails details) {
    if (!ref.read(gesturesEnabledProvider) || _locked) return;
    _hideControlsTimer?.cancel();
    _horizontalDragDistance = 0;
    _seekOrigin = _currentPosition;
    _seekPreview = _seekOrigin;
    setState(() {
      _seeking = true;
      _controlsVisible = true;
    });
  }

  void _updateHorizontalSeek(DragUpdateDetails details) {
    if (!ref.read(gesturesEnabledProvider) || !_seeking) return;
    _horizontalDragDistance += details.delta.dx;
    final width = MediaQuery.sizeOf(context).width;
    final interval = ref.read(seekIntervalProvider);
    _seekPreview = horizontalSeekTarget(
      origin: _seekOrigin,
      dragDistance: _horizontalDragDistance,
      screenWidth: width,
      seekIntervalSeconds: interval,
      duration: _currentDuration,
    );
    setState(() {});
  }

  void _endHorizontalSeek(DragEndDetails details) {
    if (!_seeking) return;
    final position = _seekPreview;
    setState(() => _seeking = false);
    unawaited(_seekTo(position));
  }

  void _cancelHorizontalSeek() {
    if (_seeking && mounted) {
      setState(() => _seeking = false);
      _scheduleControlsHide();
    }
  }

  Future<Uri> _audioSourceUri() async {
    if (widget.media.kind == MediaKind.device) {
      final asset = await PhotoLibraryService().assetFor(widget.media);
      final file = await asset?.file;
      if (file == null) {
        throw StateError('This video is no longer available.');
      }
      return Uri.file(file.path);
    }
    if (widget.media.kind == MediaKind.file) {
      final file = File(widget.media.source);
      if (!await file.exists()) {
        throw StateError('This file is no longer available.');
      }
      return Uri.file(file.path);
    }
    return Uri.parse(widget.media.source);
  }

  Future<void> _toggleAudioOnly() async {
    if (_audioOnlyMode) {
      final player = _audioPlayer;
      if (player == null) return;
      final position = player.position;
      final duration = player.duration ?? _audioDuration;
      await player.pause();
      await _saveProgress(
        positionOverride: position,
        durationOverride: duration,
      );
      await BackgroundAudioPlayback.instance.stop();
      await _detachAudioSubscriptions();
      if (mounted) {
        setState(() {
          _audioOnlyMode = false;
          _audioPlayer = null;
        });
      }
      if (ref.read(keepScreenAwakeProvider)) {
        unawaited(WakelockPlus.enable());
      }
      await _initializePlayer(startPosition: position);
      return;
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final position = controller.value.position;
    final duration = controller.value.duration;
    final speed = controller.value.playbackSpeed;
    await controller.pause();
    controller.removeListener(_onPlayerChanged);
    _controller = null;
    await controller.dispose();
    unawaited(WakelockPlus.disable());

    final player = BackgroundAudioPlayback.instance.player;
    _audioPlayer = player;
    _audioPosition = position;
    _audioDuration = duration;
    _audioOnlyMode = true;
    _attachAudioSubscriptions(player);
    if (mounted) setState(() {});

    try {
      await player.setSpeed(speed);
      final repository = ref.read(mediaRepositoryProvider);
      await BackgroundAudioPlayback.instance.start(
        media: widget.media.copyWith(durationMs: duration.inMilliseconds),
        source: await _audioSourceUri(),
        position: position,
        onProgress: (position, duration) async {
          await repository.savePlayback(
            widget.media.id,
            position.inMilliseconds,
            duration.inMilliseconds,
          );
          if (mounted) {
            ref.invalidate(recentMediaProvider);
            ref.invalidate(mediaLibraryProvider);
          }
        },
        onError: (error) {
          if (mounted) _showToast('Could not save playback progress: $error');
        },
      );
      _scheduleControlsHide();
    } catch (error) {
      await BackgroundAudioPlayback.instance.stop();
      await _detachAudioSubscriptions();
      _audioPlayer = null;
      _audioOnlyMode = false;
      if (mounted) setState(() => _loadError = null);
      await _initializePlayer(startPosition: position);
      if (mounted) _showToast('Could not start audio-only playback: $error');
    }
  }

  void _attachAudioSubscriptions(AudioPlayer player) {
    _audioPositionSubscription = player.positionStream.listen(
      _onAudioPositionChanged,
    );
    _audioStateSubscription = player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _handlePlaybackCompleted();
      } else {
        _completionHandled = false;
      }
      if (mounted) setState(() {});
    });
    _audioErrorSubscription = player.errorStream.listen((error) {
      if (mounted) _showToast('Audio playback failed: $error');
    });
  }

  Future<void> _detachAudioSubscriptions() async {
    await _audioPositionSubscription?.cancel();
    await _audioStateSubscription?.cancel();
    await _audioErrorSubscription?.cancel();
    _audioPositionSubscription = null;
    _audioStateSubscription = null;
    _audioErrorSubscription = null;
  }

  Future<void> _toggleMute() async {
    _muted = !_muted;
    if (_audioOnlyMode) {
      await _audioPlayer?.setVolume(_muted ? 0 : 1);
    } else {
      await _controller?.setVolume(_muted ? 0 : 1);
    }
    if (mounted) setState(() {});
  }

  Future<void> _selectSubtitle() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['srt', 'vtt'],
    );
    if (result.isEmpty || !mounted) return;
    final path = result.single.path;
    if (path == null) {
      setState(() => _subtitleError = 'Could not open that subtitle file.');
      return;
    }
    final contents = await File(path).readAsString();
    setState(() {
      _subtitleContents = contents;
      _subtitleError = null;
    });
    final oldPosition = _controller?.value.position ?? Duration.zero;
    final wasPlaying = _controller?.value.isPlaying ?? false;
    _controller?.removeListener(_onPlayerChanged);
    await _controller?.dispose();
    _controller = null;
    await _initializePlayer();
    final next = _controller;
    if (next != null && oldPosition > Duration.zero) {
      await next.seekTo(oldPosition);
      if (!wasPlaying) await next.pause();
    }
  }

  Future<void> _showAudioTracks() async {
    final controller = _controller;
    if (controller == null || !controller.isAudioTrackSupportAvailable()) {
      _showToast('Audio track selection is not supported on this device.');
      return;
    }
    final tracks = await controller.getAudioTracks();
    if (!mounted) return;
    if (tracks.isEmpty) {
      _showToast('This video has no alternate audio tracks.');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Text(
                'Audio track',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            ...tracks.map(
              (track) => ListTile(
                leading: Icon(
                  track.isSelected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: track.isSelected ? AppColors.cyan : null,
                ),
                title: Text(
                  track.label ?? track.language?.toUpperCase() ?? 'Audio track',
                ),
                subtitle: Text(
                  [
                    if (track.language != null) track.language!,
                    if (track.codec != null) track.codec!,
                    if (track.channelCount != null)
                      '${track.channelCount} channels',
                  ].join(' · '),
                ),
                onTap: () async {
                  await controller.selectAudioTrack(track.id);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showVideoTracks() async {
    final controller = _controller;
    if (controller == null || !controller.isVideoTrackSupportAvailable()) {
      _showToast('Quality selection is not supported by this stream.');
      return;
    }
    final tracks = await controller.getVideoTracks();
    if (!mounted) return;
    if (tracks.isEmpty) {
      _showToast('This stream does not expose quality levels.');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Text(
                'Stream quality',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome_rounded),
              title: const Text('Auto'),
              subtitle: const Text('Let the player adapt to your connection'),
              onTap: () async {
                await controller.selectVideoTrack(null);
                if (context.mounted) Navigator.pop(context);
              },
            ),
            ...tracks.map(
              (track) => ListTile(
                leading: Icon(
                  track.isSelected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: track.isSelected ? AppColors.cyan : null,
                ),
                title: Text(
                  track.label ??
                      (track.height == null
                          ? 'Video quality'
                          : '${track.height}p'),
                ),
                subtitle: Text(
                  [
                    if (track.bitrate != null)
                      '${(track.bitrate! / 1000).round()} kbps',
                    if (track.codec != null) track.codec!,
                  ].join(' · '),
                ),
                onTap: () async {
                  await controller.selectVideoTrack(track);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showVideoOptions() {
    final controller = _controller;
    final audioAvailable = controller?.isAudioTrackSupportAvailable() ?? false;
    final qualityAvailable =
        controller?.isVideoTrackSupportAvailable() ?? false;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.palette.backgroundSecondary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 4, 14),
                child: Row(
                  children: [
                    const _PlayerOptionIcon(icon: Icons.tune_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Player options',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Playback, display and video tools',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: context.palette.textSecondary,
                                  fontSize: 12,
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close options',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const _PlayerOptionSection('CAPTURE & EDIT'),
              _PlayerOptionTile(
                icon: Icons.camera_alt_rounded,
                title: 'Capture frame',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_captureScreenshot());
                },
              ),
              _PlayerOptionTile(
                icon: Icons.closed_caption_rounded,
                title: 'Subtitles',
                onTap: () {
                  Navigator.pop(context);
                  _showSubtitleOptions();
                },
              ),
              _PlayerOptionTile(
                icon: Icons.content_cut_rounded,
                title: 'Trim video',
                subtitle: widget.media.kind == MediaKind.stream
                    ? 'Available for local videos'
                    : null,
                onTap: widget.media.kind == MediaKind.stream
                    ? null
                    : () {
                        Navigator.pop(context);
                        unawaited(_openTrimmer(asGif: false));
                      },
              ),
              _PlayerOptionTile(
                icon: Icons.gif_box_rounded,
                title: 'Create GIF',
                subtitle: widget.media.kind == MediaKind.stream
                    ? 'Available for local videos'
                    : 'Select up to 8 seconds',
                onTap: widget.media.kind == MediaKind.stream
                    ? null
                    : () {
                        Navigator.pop(context);
                        unawaited(_openTrimmer(asGif: true));
                      },
              ),
              const _PlayerOptionSection('PLAYBACK & DISPLAY'),
              _PlayerOptionTile(
                icon: Icons.speed_rounded,
                title: 'Playback speed',
                subtitle:
                    '${(_audioOnlyMode ? (_audioPlayer?.speed ?? 1) : (controller?.value.playbackSpeed ?? 1)).toStringAsFixed(2)}×',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_showSpeedOptions());
                },
              ),
              _PlayerOptionTile(
                icon: _muted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                title: _muted ? 'Unmute' : 'Mute',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_toggleMute());
                },
              ),
              _PlayerOptionTile(
                icon: Icons.audiotrack_rounded,
                title: 'Audio track',
                subtitle: audioAvailable ? null : 'Not supported',
                onTap: audioAvailable
                    ? () {
                        Navigator.pop(context);
                        _showAudioTracks();
                      }
                    : null,
              ),
              _PlayerOptionTile(
                icon: Icons.high_quality_rounded,
                title: 'Stream quality',
                subtitle: qualityAvailable ? null : 'Not available',
                onTap: qualityAvailable
                    ? () {
                        Navigator.pop(context);
                        _showVideoTracks();
                      }
                    : null,
              ),
              _PlayerOptionTile(
                icon: Icons.aspect_ratio_rounded,
                title: 'Aspect ratio',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_showAspectOptions());
                },
              ),
              _PlayerOptionTile(
                icon: Icons.screen_rotation_alt_rounded,
                title: 'Rotate / fullscreen',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_toggleFullscreen());
                },
              ),
              _PlayerOptionTile(
                icon: Icons.picture_in_picture_alt_rounded,
                title: 'Minimize to picture-in-picture',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_enterPictureInPicture());
                },
              ),
              _PlayerOptionTile(
                icon: Icons.share_rounded,
                title: 'Share video',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_shareCurrentVideo());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSpeedOptions() async {
    const speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
    final selectedSpeed = _audioOnlyMode
        ? (_audioPlayer?.speed ?? 1)
        : (_controller?.value.playbackSpeed ?? 1);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final speed in speeds)
              ListTile(
                leading: const Icon(Icons.speed_rounded),
                title: Text(
                  speed == 1 ? '1× Normal' : '${speed.toStringAsFixed(2)}×',
                ),
                trailing: speed == selectedSpeed
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  Navigator.pop(context);
                  unawaited(_setSpeed(speed));
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _captureScreenshot() async {
    try {
      final renderObject = _captureBoundaryKey.currentContext
          ?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('The video frame is not ready to capture.');
      }
      final image = await renderObject.toImage(pixelRatio: 1.5);
      Uint8List? pngBytes;
      try {
        final bytes = await image.toByteData(format: ImageByteFormat.png);
        pngBytes = bytes?.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      } finally {
        image.dispose();
      }
      if (pngBytes == null) {
        throw StateError('The video frame could not be encoded.');
      }
      if (!mounted) return;

      final shouldSave =
          await showDialog<bool>(
            context: context,
            builder: (context) => Dialog(
              backgroundColor: context.palette.backgroundSecondary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.camera_alt_rounded, size: 23),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Screenshot preview',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close preview',
                          onPressed: () => Navigator.pop(context, false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: double.infinity,
                        height: 220,
                        color: Colors.black,
                        child: Image.memory(
                          pngBytes!,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white70,
                                  size: 36,
                                ),
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'This video frame will be saved to your gallery.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () => Navigator.pop(context, true),
                          icon: const Icon(Icons.save_alt_rounded),
                          label: const Text('Save to gallery'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ) ??
          false;
      if (!shouldSave || !mounted) return;

      final permission = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          androidPermission: AndroidPermission(
            type: RequestType.image,
            mediaLocation: false,
          ),
        ),
      );
      if (!permission.hasAccess && !Platform.isAndroid) {
        throw StateError(
          'Photo library access is required to save screenshots.',
        );
      }

      final filename =
          'visionplay_${DateTime.now().millisecondsSinceEpoch}.png';
      await PhotoManager.editor.saveImage(
        pngBytes,
        filename: filename,
        title: filename,
        desc: 'Video frame captured in VisionPlay',
        relativePath: 'Pictures/VisionPlay',
      );
      if (mounted) _showToast('Screenshot saved to Pictures/VisionPlay.');
    } catch (error) {
      if (mounted) _showToast('Could not save screenshot: $error');
    }
  }

  Future<void> _shareCurrentVideo() async {
    try {
      await MediaShareService().share(widget.media);
    } catch (error) {
      _showToast('Could not share video: $error');
    }
  }

  Future<void> _enterPictureInPicture() async {
    if (!Platform.isAndroid) {
      _showToast(
        'Picture-in-picture is not available on this platform. Background audio remains available.',
      );
      return;
    }
    try {
      final entered = await const MethodChannel('visionplay/player')
          .invokeMethod<bool>('enterPictureInPicture');
      if (entered != true) {
        _showToast('Picture-in-picture could not be started.');
      }
    } on PlatformException catch (error) {
      _showToast('Picture-in-picture failed: ${error.message ?? error.code}');
    }
  }

  Future<void> _openTrimmer({required bool asGif}) async {
    if (widget.media.kind == MediaKind.stream) {
      _showToast('Trimming is available for local video files only.');
      return;
    }
    await context.push(
      '/trim',
      extra: TrimRouteArguments(media: widget.media, asGif: asGif),
    );
  }

  Future<void> _showAspectOptions() async {
    final selected = await showModalBottomSheet<BoxFit>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FitOption(
              label: 'Fit',
              detail: 'Show the whole frame',
              fit: BoxFit.contain,
              selected: _videoFit == BoxFit.contain,
            ),
            _FitOption(
              label: 'Fill',
              detail: 'Fill screen and crop edges',
              fit: BoxFit.cover,
              selected: _videoFit == BoxFit.cover,
            ),
            _FitOption(
              label: 'Stretch',
              detail: 'Fill screen without cropping',
              fit: BoxFit.fill,
              selected: _videoFit == BoxFit.fill,
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) setState(() => _videoFit = selected);
  }

  Future<void> _toggleFullscreen() async {
    final next = !_fullscreen;
    setState(() => _fullscreen = next);
    if (next) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  Future<void> _beginVerticalGesture(DragStartDetails details) async {
    if (!ref.read(gesturesEnabledProvider)) return;
    _hideControlsTimer?.cancel();
    _verticalGestureOnLeft =
        details.globalPosition.dx < MediaQuery.sizeOf(context).width / 2;
    if (_verticalGestureOnLeft) {
      _gestureValue = await ScreenBrightness().application;
    } else {
      _gestureValue = await VolumeController.instance.getVolume();
    }
  }

  Future<void> _updateVerticalGesture(DragUpdateDetails details) async {
    if (!ref.read(gesturesEnabledProvider)) return;
    final delta = -details.delta.dy / MediaQuery.sizeOf(context).height;
    _gestureValue = (_gestureValue + delta).clamp(0, 1);
    if (_verticalGestureOnLeft) {
      await ScreenBrightness().setApplicationScreenBrightness(_gestureValue);
    } else {
      VolumeController.instance.showSystemUI = false;
      await VolumeController.instance.setVolume(_gestureValue);
    }
    if (mounted) {
      setState(() {
        _showBrightness = _verticalGestureOnLeft;
        _showVolume = !_verticalGestureOnLeft;
      });
    }
  }

  void _endVerticalGesture(DragEndDetails details) => _clearVerticalGesture();

  void _cancelVerticalGesture() => _clearVerticalGesture();

  void _clearVerticalGesture() {
    if (mounted) {
      setState(() {
        _showBrightness = false;
        _showVolume = false;
      });
      _scheduleControlsHide();
    }
  }

  Future<void> _showSubtitleOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Subtitles',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show subtitles'),
                  value: _captionsEnabled,
                  onChanged: (value) {
                    setState(() => _captionsEnabled = value);
                    setSheetState(() {});
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.closed_caption_rounded),
                  title: const Text('Load SRT or WebVTT file'),
                  subtitle: Text(
                    _subtitleError ??
                        (_subtitleContents == null
                            ? 'Choose a subtitle file from your device'
                            : 'Subtitle file loaded'),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    await _selectSubtitle();
                  },
                ),
                Text(
                  'Text size',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Slider(
                  min: 14,
                  max: 32,
                  divisions: 9,
                  value: _captionSize,
                  label: '${_captionSize.round()}',
                  onChanged: (value) {
                    setState(() => _captionSize = value);
                    setSheetState(() {});
                  },
                ),
                Text(
                  'Vertical position',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Slider(
                  min: 0,
                  max: 60,
                  divisions: 6,
                  value: _captionOffset,
                  onChanged: (value) {
                    setState(() => _captionOffset = value);
                    setSheetState(() {});
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showToast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 1)),
      );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (_audioOnlyMode) {
        if (!ref.read(backgroundAudioEnabledProvider)) {
          unawaited(_audioPlayer?.pause());
        }
      } else {
        unawaited(_controller?.pause());
      }
      unawaited(_saveProgress());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideControlsTimer?.cancel();
    _playButtonTapTimer?.cancel();
    unawaited(_saveProgress());
    unawaited(_detachAudioSubscriptions());
    if (_audioOnlyMode && !ref.read(backgroundAudioEnabledProvider)) {
      unawaited(BackgroundAudioPlayback.instance.stop());
    }
    unawaited(_controller?.dispose());
    final queue = PlaybackQueue.instance;
    final session = _queueSession;
    if (session != null) queue.endPlaybackSession(session);
    if (!ref.read(keepScreenAwakeProvider) || !queue.hasActivePlayback) {
      unawaited(WakelockPlus.disable());
    }
    unawaited(ScreenBrightness().resetApplicationScreenBrightness());
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final gesturesEnabled = ref.watch(gesturesEnabledProvider);
    ref.listen(keepScreenAwakeProvider, (previous, enabled) {
      unawaited(
        enabled && !_audioOnlyMode
            ? WakelockPlus.enable()
            : WakelockPlus.disable(),
      );
    });
    final playerBackground = ref.watch(playerBackgroundImageProvider);
    final isReady =
        _audioOnlyMode ||
        (controller != null && controller.value.isInitialized);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: _PlayerBackdrop(imagePath: playerBackground),
            ),
            if (_audioOnlyMode)
              _AudioOnlySurface(
                media: widget.media,
                position: _currentPosition,
                duration: _currentDuration,
                imagePath: playerBackground,
              )
            else if (controller != null && controller.value.isInitialized)
              Positioned.fill(
                child: _VideoSurface(
                  controller: controller,
                  fit: _videoFit,
                  captureKey: _captureBoundaryKey,
                ),
              )
            else if (_loadError != null)
              _PlayerError(
                message: _loadError!,
                onBack: () => context.pop(),
                onRetry: () {
                  setState(() {
                    _loadError = null;
                    _controller = null;
                  });
                  _initializePlayer();
                },
              )
            else
              const Center(
                child: CircularProgressIndicator(color: AppColors.cyan),
              ),
            if (isReady)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _locked ? null : _showControls,
                onDoubleTapDown: gesturesEnabled && !_locked
                    ? (details) => _tapX = details.localPosition.dx
                    : null,
                onDoubleTap: gesturesEnabled && !_locked
                    ? () {
                        final width = MediaQuery.sizeOf(context).width;
                        switch (doubleTapActionForPosition(
                          tapX: _tapX ?? width / 2,
                          screenWidth: width,
                        )) {
                          case PlayerDoubleTapAction.seekBackward:
                            unawaited(_seekBy(-30));
                          case PlayerDoubleTapAction.seekForward:
                            unawaited(_seekBy(30));
                          case PlayerDoubleTapAction.playPause:
                            unawaited(_togglePlay());
                        }
                      }
                    : null,
                onHorizontalDragStart: gesturesEnabled && !_locked
                    ? _beginHorizontalSeek
                    : null,
                onHorizontalDragUpdate: gesturesEnabled && !_locked
                    ? _updateHorizontalSeek
                    : null,
                onHorizontalDragEnd: gesturesEnabled && !_locked
                    ? _endHorizontalSeek
                    : null,
                onHorizontalDragCancel: gesturesEnabled && !_locked
                    ? _cancelHorizontalSeek
                    : null,
                onVerticalDragStart: gesturesEnabled && !_locked
                    ? _beginVerticalGesture
                    : null,
                onVerticalDragUpdate: gesturesEnabled && !_locked
                    ? _updateVerticalGesture
                    : null,
                onVerticalDragEnd: gesturesEnabled ? _endVerticalGesture : null,
                onVerticalDragCancel: gesturesEnabled
                    ? _cancelVerticalGesture
                    : null,
                child: const SizedBox.expand(),
              ),
            if (_seeking)
              IgnorePointer(
                child: Center(
                  child: _SeekPreview(
                    position: _seekPreview,
                    difference: _seekPreview - _seekOrigin,
                  ),
                ),
              ),
            if (_showBrightness || _showVolume)
              IgnorePointer(
                child: Center(
                  child: _GestureIndicator(
                    icon: _showBrightness
                        ? Icons.light_mode_rounded
                        : Icons.volume_up_rounded,
                    value: _gestureValue,
                  ),
                ),
              ),
            if (!_audioOnlyMode &&
                controller != null &&
                controller.value.isInitialized &&
                controller.value.isBuffering)
              const Center(
                child: CircularProgressIndicator(color: AppColors.cyan),
              ),
            if (_audioOnlyMode &&
                _audioPlayer?.processingState == ProcessingState.buffering)
              const Center(
                child: CircularProgressIndicator(color: AppColors.cyan),
              ),
            if (controller != null &&
                controller.value.isInitialized &&
                _captionsEnabled &&
                controller.value.caption.text.isNotEmpty)
              Positioned(
                left: 20,
                right: 20,
                bottom: 160 + _captionOffset,
                child: Center(
                  child: ClosedCaption(
                    text: controller.value.caption.text,
                    textStyle: TextStyle(
                      color: Colors.white,
                      fontSize: _captionSize,
                      fontWeight: FontWeight.w600,
                      shadows: const [
                        Shadow(blurRadius: 5, color: Colors.black),
                        Shadow(blurRadius: 10, color: Colors.black),
                      ],
                    ),
                  ),
                ),
              ),
            if (_controlsVisible && !_locked)
              _PlayerControls(
                media: widget.media,
                fullscreen: _fullscreen,
                audioOnly: _audioOnlyMode,
                muted: _muted,
                playing: _isPlaying,
                position: _currentPosition,
                duration: _currentDuration,
                onBack: () => context.pop(),
                onPlayPause: _handlePlayButtonTap,
                onSeek: _seekBy,
                onSeekTo: (position) => unawaited(_seekTo(position)),
                onFullscreen: _toggleFullscreen,
                onMoreOptions: _showVideoOptions,
                onScreenshot: _captureScreenshot,
                onShare: _shareCurrentVideo,
                onSubtitles: _showSubtitleOptions,
                onPreviousVideo: _playPreviousVideo,
                onNextVideo: _playNextVideo,
                onAspectOptions: () => unawaited(_showAspectOptions()),
                onSpeedOptions: () => unawaited(_showSpeedOptions()),
                onToggleAudioOnly: _toggleAudioOnly,
                onToggleMute: () => unawaited(_toggleMute()),
                onLock: () => setState(() {
                  _locked = true;
                  _controlsVisible = false;
                }),
              ),
            if (_locked)
              Positioned(
                top: 16,
                left: 16,
                child: IconButton.filledTonal(
                  tooltip: 'Unlock controls',
                  onPressed: () => setState(() {
                    _locked = false;
                    _controlsVisible = true;
                  }),
                  icon: const Icon(Icons.lock_rounded),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlayerBackdrop extends StatelessWidget {
  const _PlayerBackdrop({required this.imagePath});

  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF080D18)),
        if (imagePath != null)
          Image.file(
            File(imagePath!),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                const ColoredBox(color: Color(0xFF080D18)),
          ),
        ColoredBox(color: Colors.black.withValues(alpha: 0.26)),
      ],
    );
  }
}

class _AudioOnlySurface extends StatelessWidget {
  const _AudioOnlySurface({
    required this.media,
    required this.position,
    required this.duration,
    required this.imagePath,
  });

  final MediaItem media;
  final Duration position;
  final Duration duration;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 176,
              height: 176,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white24),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black45,
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ],
                color: const Color(0xFF17243A),
              ),
              child: imagePath == null
                  ? const Icon(
                      Icons.graphic_eq_rounded,
                      color: AppColors.cyan,
                      size: 78,
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(27),
                      child: Image.file(
                        File(imagePath!),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(
                              Icons.graphic_eq_rounded,
                              color: AppColors.cyan,
                              size: 78,
                            ),
                      ),
                    ),
            ),
            const SizedBox(height: 28),
            Text(
              media.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Audio only · ${formatDuration(position.inMilliseconds)} / ${formatDuration(duration.inMilliseconds)}',
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeekPreview extends StatelessWidget {
  const _SeekPreview({required this.position, required this.difference});

  final Duration position;
  final Duration difference;

  @override
  Widget build(BuildContext context) {
    final sign = difference.isNegative ? '−' : '+';
    final absolute = difference.isNegative ? -difference : difference;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$sign${formatDuration(absolute.inMilliseconds)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatDuration(position.inMilliseconds),
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _VideoSurface extends StatelessWidget {
  const _VideoSurface({
    required this.controller,
    required this.fit,
    required this.captureKey,
  });

  final VideoPlayerController controller;
  final BoxFit fit;
  final GlobalKey captureKey;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, child) {
        if (!value.isInitialized || value.size.isEmpty) {
          return const SizedBox.shrink();
        }
        final size = value.size;
        return FittedBox(
          fit: fit,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: RepaintBoundary(key: captureKey, child: child),
          ),
        );
      },
      child: VideoPlayer(controller),
    );
  }
}

class _PlayerControls extends StatelessWidget {
  const _PlayerControls({
    required this.media,
    required this.fullscreen,
    required this.audioOnly,
    required this.muted,
    required this.playing,
    required this.position,
    required this.duration,
    required this.onBack,
    required this.onPlayPause,
    required this.onSeek,
    required this.onSeekTo,
    required this.onFullscreen,
    required this.onMoreOptions,
    required this.onScreenshot,
    required this.onShare,
    required this.onSubtitles,
    required this.onPreviousVideo,
    required this.onNextVideo,
    required this.onAspectOptions,
    required this.onSpeedOptions,
    required this.onToggleAudioOnly,
    required this.onToggleMute,
    required this.onLock,
  });

  final MediaItem media;
  final bool fullscreen;
  final bool audioOnly;
  final bool muted;
  final bool playing;
  final Duration position;
  final Duration duration;
  final VoidCallback onBack;
  final VoidCallback onPlayPause;
  final ValueChanged<int> onSeek;
  final ValueChanged<Duration> onSeekTo;
  final VoidCallback onFullscreen;
  final VoidCallback onMoreOptions;
  final VoidCallback onScreenshot;
  final VoidCallback onShare;
  final VoidCallback onSubtitles;
  final VoidCallback onPreviousVideo;
  final VoidCallback onNextVideo;
  final VoidCallback onAspectOptions;
  final VoidCallback onSpeedOptions;
  final VoidCallback onToggleAudioOnly;
  final VoidCallback onToggleMute;
  final VoidCallback onLock;

  @override
  Widget build(BuildContext context) {
    final durationMs = duration.inMilliseconds;
    final positionMs = position.inMilliseconds
        .clamp(0, math.max(1, durationMs))
        .toInt();

    return Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.22, 0.7, 1],
                  colors: [
                    Color(0xB8000000),
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xD9000000),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 12,
          left: 16,
          right: 16,
          child: Row(
            children: [
              _PlayerToolButton(
                tooltip: 'Back',
                icon: Icons.arrow_back_rounded,
                onPressed: onBack,
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      media.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontSize: 20,
                        fontStyle: FontStyle.italic,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (audioOnly)
                      const Text(
                        'AUDIO ONLY',
                        style: TextStyle(
                          color: AppColors.cyan,
                          fontSize: 10,
                          letterSpacing: 1.4,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xE61A1A1A),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PlayerToolButton(
                      tooltip: audioOnly
                          ? 'Return to video'
                          : 'Listen to audio only',
                      onPressed: onToggleAudioOnly,
                      icon: audioOnly
                          ? Icons.videocam_rounded
                          : Icons.headphones_rounded,
                    ),
                    _PlayerToolButton(
                      tooltip: 'Subtitles',
                      icon: Icons.subtitles_rounded,
                      onPressed: onSubtitles,
                    ),
                    _PlayerToolButton(
                      tooltip: muted ? 'Unmute' : 'Mute',
                      icon: muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      onPressed: onToggleMute,
                    ),
                    _PlayerToolButton(
                      tooltip: 'More player options',
                      icon: Icons.more_horiz_rounded,
                      onPressed: onMoreOptions,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 68,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xE61A1A1A),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PlayerToolButton(
                  tooltip: 'Capture video frame',
                  icon: Icons.camera_alt_rounded,
                  onPressed: onScreenshot,
                ),
                _PlayerToolButton(
                  tooltip: 'Share video',
                  icon: Icons.share_rounded,
                  onPressed: onShare,
                ),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PlayerToolButton(
                  tooltip: 'Previous video',
                  icon: Icons.skip_previous_rounded,
                  iconSize: 34,
                  onPressed: onPreviousVideo,
                ),
                const SizedBox(width: 8),
                _PlayerToolButton(
                  tooltip: 'Back 10 seconds',
                  icon: Icons.replay_10_rounded,
                  iconSize: 32,
                  onPressed: () => onSeek(-10),
                ),
                const SizedBox(width: 10),
                IconButton(
                  tooltip: playing ? 'Pause' : 'Play',
                  onPressed: onPlayPause,
                  color: Colors.white,
                  constraints: const BoxConstraints.tightFor(
                    width: 56,
                    height: 56,
                  ),
                  iconSize: 42,
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                _PlayerToolButton(
                  tooltip: 'Forward 10 seconds',
                  icon: Icons.forward_10_rounded,
                  iconSize: 32,
                  onPressed: () => onSeek(10),
                ),
                const SizedBox(width: 8),
                _PlayerToolButton(
                  tooltip: 'Next video',
                  icon: Icons.skip_next_rounded,
                  iconSize: 34,
                  onPressed: onNextVideo,
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 18,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Row(
                  children: [
                    Text(
                      formatDuration(positionMs),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      formatDuration(durationMs),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3.5,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white54,
                  thumbColor: Colors.white,
                  overlayColor: Colors.white12,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 9,
                  ),
                ),
                child: Slider(
                  min: 0,
                  max: math.max(1, durationMs).toDouble(),
                  value: positionMs.toDouble(),
                  onChanged: durationMs > 0
                      ? (value) =>
                            onSeekTo(Duration(milliseconds: value.round()))
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: math
                    .min(MediaQuery.sizeOf(context).width - 48, 390)
                    .toDouble(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xE61A1A1A),
                  borderRadius: BorderRadius.circular(36),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _PlayerToolButton(
                      tooltip: fullscreen ? 'Exit fullscreen' : 'Fullscreen',
                      icon: fullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      iconSize: 23,
                      onPressed: onFullscreen,
                    ),
                    _PlayerToolButton(
                      tooltip: 'Aspect ratio',
                      icon: Icons.aspect_ratio_rounded,
                      iconSize: 23,
                      onPressed: onAspectOptions,
                    ),
                    _PlayerToolButton(
                      tooltip: 'Playback speed',
                      icon: Icons.speed_rounded,
                      iconSize: 23,
                      onPressed: onSpeedOptions,
                    ),
                    _PlayerToolButton(
                      tooltip: 'Lock controls',
                      icon: Icons.lock_open_rounded,
                      iconSize: 23,
                      onPressed: onLock,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlayerToolButton extends StatelessWidget {
  const _PlayerToolButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.iconSize = 21,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final double iconSize;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    color: Colors.white,
    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: iconSize),
  );
}

class _PlayerOptionIcon extends StatelessWidget {
  const _PlayerOptionIcon({required this.icon, this.enabled = true});

  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: 23,
      color: enabled
          ? context.palette.textPrimary
          : context.palette.textSecondary.withValues(alpha: 0.55),
    );
  }
}

class _PlayerOptionTile extends StatelessWidget {
  const _PlayerOptionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _PlayerOptionIcon(icon: icon, enabled: onTap != null),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onTap: onTap,
    );
  }
}

class _PlayerOptionSection extends StatelessWidget {
  const _PlayerOptionSection(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: context.palette.textSecondary,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _GestureIndicator extends StatelessWidget {
  const _GestureIndicator({required this.icon, required this.value});

  final IconData icon;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.cyan, size: 26),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: value,
            color: AppColors.cyan,
            backgroundColor: Colors.white24,
          ),
          const SizedBox(height: 8),
          Text(
            '${(value * 100).round()}%',
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _FitOption extends StatelessWidget {
  const _FitOption({
    required this.label,
    required this.detail,
    required this.fit,
    required this.selected,
  });

  final String label;
  final String detail;
  final BoxFit fit;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(label),
      subtitle: Text(detail),
      trailing: selected
          ? const Icon(Icons.check_rounded, color: AppColors.cyan)
          : null,
      onTap: () => Navigator.pop(context, fit),
    );
  }
}

class _PlayerError extends StatelessWidget {
  const _PlayerError({
    required this.message,
    required this.onBack,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.danger,
              size: 42,
            ),
            const SizedBox(height: 14),
            const Text(
              'Could not play this video',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              children: [
                OutlinedButton(onPressed: onBack, child: const Text('Go back')),
                FilledButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WebVttCaptionFile extends ClosedCaptionFile {
  _WebVttCaptionFile(String contents) : captions = _parse(contents);

  @override
  final List<Caption> captions;

  static List<Caption> _parse(String contents) {
    final blocks = contents
        .replaceAll('\r', '')
        .split(RegExp(r'\n\s*\n'))
        .skipWhile((block) => block.trim().startsWith('WEBVTT'));
    final captions = <Caption>[];
    final timing = RegExp(
      r'(\d{2}):(\d{2}):(\d{2})[.,](\d{3})\s+-->\s+'
      r'(\d{2}):(\d{2}):(\d{2})[.,](\d{3})',
    );
    for (final block in blocks) {
      final lines = block.trim().split('\n');
      final timingIndex = lines.indexWhere((line) => timing.hasMatch(line));
      if (timingIndex < 0 || timingIndex + 1 >= lines.length) continue;
      final match = timing.firstMatch(lines[timingIndex])!;
      int toMilliseconds(int hour, int minute, int second, int millisecond) =>
          ((hour * 60 + minute) * 60 + second) * 1000 + millisecond;
      captions.add(
        Caption(
          number: captions.length + 1,
          start: Duration(
            milliseconds: toMilliseconds(
              int.parse(match.group(1)!),
              int.parse(match.group(2)!),
              int.parse(match.group(3)!),
              int.parse(match.group(4)!),
            ),
          ),
          end: Duration(
            milliseconds: toMilliseconds(
              int.parse(match.group(5)!),
              int.parse(match.group(6)!),
              int.parse(match.group(7)!),
              int.parse(match.group(8)!),
            ),
          ),
          text: lines.skip(timingIndex + 1).join('\n'),
        ),
      );
    }
    return captions;
  }
}
