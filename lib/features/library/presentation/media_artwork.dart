import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

class MediaArtwork extends ConsumerWidget {
  const MediaArtwork({required this.media, this.borderRadius = 16, super.key});

  final MediaItem media;
  final double borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final thumbnail = media.kind == MediaKind.device
        ? ref.watch(mediaThumbnailProvider(media.source))
        : const AsyncValue.data(null);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.blue.withValues(alpha: 0.26),
                  AppColors.cyan.withValues(alpha: 0.08),
                  palette.surface,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          if (thumbnail case AsyncData(:final value?))
            Image.memory(value, fit: BoxFit.cover)
          else
            Center(
              child: Icon(
                media.kind == MediaKind.stream
                    ? Icons.wifi_tethering_rounded
                    : Icons.movie_creation_outlined,
                color: AppColors.cyan.withValues(alpha: 0.8),
                size: 34,
              ),
            ),
          if (media.durationMs > 0)
            Positioned(
              right: 8,
              bottom: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  child: Text(
                    formatDuration(media.durationMs),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          if (media.isResumable)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                value: media.positionMs / media.durationMs,
                minHeight: 3,
                backgroundColor: Colors.white24,
                color: AppColors.cyan,
              ),
            ),
        ],
      ),
    );
  }
}

String formatDuration(int milliseconds) {
  final duration = Duration(milliseconds: milliseconds);
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
