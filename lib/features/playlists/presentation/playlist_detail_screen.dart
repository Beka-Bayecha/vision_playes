import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/library/presentation/media_artwork.dart';

class PlaylistDetailScreen extends ConsumerWidget {
  const PlaylistDetailScreen({required this.playlistId, super.key});

  final int playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(playlistItemsProvider(playlistId));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          ref
                  .watch(playlistsProvider)
                  .maybeWhen(
                    data: (playlists) => playlists
                        .where((playlist) => playlist.id == playlistId)
                        .firstOrNull
                        ?.name,
                    orElse: () => null,
                  ) ??
              'Playlist',
        ),
        actions: [
          IconButton(
            tooltip: 'Add videos',
            onPressed: () => context.go('/library'),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            Center(child: Text('Could not load playlist: $error')),
        data: (videos) => videos.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.playlist_add_rounded,
                        color: AppColors.cyan,
                        size: 42,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'This playlist is ready for a first pick.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Choose a video in your library and use its menu to add it here.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => context.go('/library'),
                        icon: const Icon(Icons.video_library_outlined),
                        label: const Text('Browse library'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: videos.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 10),
                itemBuilder: (context, index) => _PlaylistVideoTile(
                  media: videos[index],
                  onRemove: () async {
                    await ref
                        .read(mediaRepositoryProvider)
                        .removeFromPlaylist(playlistId, videos[index].id);
                    ref.invalidate(playlistItemsProvider(playlistId));
                    ref.invalidate(playlistsProvider);
                  },
                ),
              ),
      ),
    );
  }
}

class _PlaylistVideoTile extends StatelessWidget {
  const _PlaylistVideoTile({required this.media, required this.onRemove});

  final MediaItem media;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.backgroundSecondary,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => context.push('/player', extra: media),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: 64,
                child: MediaArtwork(media: media, borderRadius: 11),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      media.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      media.durationMs > 0
                          ? formatDuration(media.durationMs)
                          : 'Video',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove from playlist',
                onPressed: onRemove,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
