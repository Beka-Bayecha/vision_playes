import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';
import 'package:video_trimmer/video_trimmer.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/features/library/data/media_share_service.dart';
import 'package:vision_player/features/library/data/photo_library_service.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/player/domain/trim_route_args.dart';

class TrimScreen extends ConsumerStatefulWidget {
  const TrimScreen({required this.arguments, super.key});

  final TrimRouteArguments arguments;

  @override
  ConsumerState<TrimScreen> createState() => _TrimScreenState();
}

class _TrimScreenState extends ConsumerState<TrimScreen> {
  final Trimmer _trimmer = Trimmer();
  bool _loading = true;
  bool _saving = false;
  bool _previewPlaying = false;
  String? _error;
  double _startValue = 0;
  double _endValue = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadVideo());
  }

  Future<void> _loadVideo() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final media = widget.arguments.media;
      final File? file;
      if (media.kind == MediaKind.device) {
        final asset = await PhotoLibraryService().assetFor(media);
        file = await asset?.file;
      } else {
        file = File(media.source);
      }
      if (file == null || !await file.exists()) {
        throw StateError('This video file is no longer available.');
      }
      await _trimmer.loadVideo(videoPath: file.path);
      if (!mounted) return;
      final durationMs =
          _trimmer.videoPlayerController!.value.duration.inMilliseconds;
      setState(() {
        _endValue = widget.arguments.asGif
            ? durationMs.clamp(0, 8000).toDouble()
            : durationMs.toDouble();
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _saveClip() async {
    if (_saving || _endValue <= _startValue) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      String? outputPath;
      await _trimmer.saveTrimmedVideo(
        startValue: _startValue,
        endValue: _endValue,
        outputType: widget.arguments.asGif ? OutputType.gif : OutputType.video,
        fpsGIF: 8,
        scaleGIF: 360,
        qualityGIF: 45,
        onSave: (path) => outputPath = path,
      );
      if (outputPath == null) {
        throw StateError('The selected video could not be exported.');
      }
      final outputFile = File(outputPath!);
      if (!await outputFile.exists()) {
        throw StateError('The exported file could not be found.');
      }
      if (widget.arguments.asGif) {
        await PhotoManager.editor.saveImageWithPath(
          outputFile.path,
          title: p.basename(outputFile.path),
          relativePath: 'Pictures/VisionPlay',
        );
      } else {
        await PhotoManager.editor.saveVideo(
          outputFile,
          title: p.basename(outputFile.path),
          relativePath: 'Movies/VisionPlay',
        );
      }
      if (!widget.arguments.asGif) {
        final title = p.basenameWithoutExtension(outputPath!);
        final item = MediaItem(
          id: 'file:${outputFile.path}',
          title: title,
          source: outputFile.path,
          kind: MediaKind.file,
          sizeBytes: await outputFile.length(),
          folder: 'Edited',
          addedAt: DateTime.now().millisecondsSinceEpoch,
        );
        await ref.read(mediaRepositoryProvider).upsertMedia(item);
        ref.invalidate(mediaLibraryProvider);
        ref.invalidate(recentMediaProvider);
      }
      await MediaShareService().shareFile(
        outputFile,
        widget.arguments.asGif ? 'VisionPlay GIF' : 'VisionPlay video clip',
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                widget.arguments.asGif
                    ? 'GIF saved to your device and ready to share'
                    : 'Video clip saved to your device and ready to share',
              ),
            ),
          );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _togglePreview() async {
    try {
      final playing = await _trimmer.videoPlaybackControl(
        startValue: _startValue,
        endValue: _endValue,
      );
      if (mounted) setState(() => _previewPlaying = playing);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _trimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.arguments.asGif ? 'Create GIF' : 'Trim video';
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to player',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(title),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null && !_trimmer.isVideoInitialized
            ? _ErrorState(message: _error!, onRetry: _loadVideo)
            : Column(
                children: [
                  const SizedBox(height: 12),
                  Expanded(
                    child: Center(
                      child: VideoViewer(
                        trimmer: _trimmer,
                        borderColor: Theme.of(context).colorScheme.primary,
                        borderWidth: 1,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _togglePreview,
                    icon: Icon(
                      _previewPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(_previewPlaying ? 'Pause preview' : 'Preview'),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: TrimViewer(
                      trimmer: _trimmer,
                      viewerWidth: MediaQuery.sizeOf(context).width - 40,
                      viewerHeight: 64,
                      maxVideoLength: widget.arguments.asGif
                          ? const Duration(seconds: 8)
                          : Duration.zero,
                      onChangeStart: (value) => _startValue = value,
                      onChangeEnd: (value) => _endValue = value,
                      onChangePlaybackState: (playing) {
                        if (mounted) {
                          setState(() => _previewPlaying = playing);
                        }
                      },
                      editorProperties: TrimEditorProperties(
                        borderPaintColor: Theme.of(context).colorScheme.primary,
                        scrubberPaintColor: Colors.white,
                        circlePaintColor: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _saveClip,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                widget.arguments.asGif
                                    ? Icons.gif_box_outlined
                                    : Icons.save_alt_rounded,
                              ),
                        label: Text(
                          _saving
                              ? 'Exporting...'
                              : widget.arguments.asGif
                              ? 'Create and share GIF'
                              : 'Save and share clip',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 42),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
