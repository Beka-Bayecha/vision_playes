import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/data/media_repository.dart';
import 'package:vision_player/features/library/data/media_delete_service.dart';
import 'package:vision_player/features/library/data/media_share_service.dart';
import 'package:vision_player/features/library/data/media_rename_service.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/library/presentation/media_artwork.dart';
import 'package:vision_player/features/player/domain/player_route_args.dart';

Future<void> showMediaActions(
  BuildContext pageContext,
  WidgetRef ref,
  MediaItem media,
) async {
  final repository = ref.read(mediaRepositoryProvider);
  final playlists = await repository.getPlaylists();
  if (!pageContext.mounted) return;
  await showModalBottomSheet<void>(
    context: pageContext,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 58,
                      height: 58,
                      child: MediaArtwork(media: media),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          media.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(sheetContext).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          media.durationMs > 0
                              ? formatDuration(media.durationMs)
                              : media.folder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(sheetContext).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _ActionTile(
                icon: Icons.play_arrow_rounded,
                title: 'Play now',
                onTap: () async {
                  try {
                    final queue = await _queueFor(repository, media);
                    if (!sheetContext.mounted) return;
                    Navigator.pop(sheetContext);
                    if (pageContext.mounted) {
                      pageContext.push(
                        '/player',
                        extra: PlayerRouteArguments(media: media, queue: queue),
                      );
                    }
                  } catch (error) {
                    if (pageContext.mounted) {
                      _showMessage(
                        pageContext,
                        'Could not load videos: $error',
                      );
                    }
                  }
                },
              ),
              _ActionTile(
                icon: Icons.headphones_rounded,
                title: 'Play in background',
                onTap: () async {
                  try {
                    final queue = await _queueFor(repository, media);
                    if (!sheetContext.mounted) return;
                    Navigator.pop(sheetContext);
                    if (pageContext.mounted) {
                      pageContext.push(
                        '/player',
                        extra: PlayerRouteArguments(
                          media: media,
                          queue: queue,
                          startInAudioOnly: true,
                        ),
                      );
                    }
                  } catch (error) {
                    if (pageContext.mounted) {
                      _showMessage(
                        pageContext,
                        'Could not load videos: $error',
                      );
                    }
                  }
                },
              ),
              _ActionTile(
                icon: Icons.queue_play_next_rounded,
                title: 'Play next',
                onTap: () {
                  PlaybackQueue.instance.addNext(media);
                  Navigator.pop(sheetContext);
                  _showMessage(
                    pageContext,
                    '${media.title} added to play next',
                  );
                },
              ),
              _ActionTile(
                icon: Icons.info_outline_rounded,
                title: 'Details',
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showMediaDetails(pageContext, media);
                },
              ),
              _ActionTile(
                icon: Icons.edit_rounded,
                title: 'Rename',
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final title = await _requestRename(pageContext, media.title);
                  if (title == null || !pageContext.mounted) return;
                  try {
                    await MediaRenameService().rename(repository, media, title);
                    if (pageContext.mounted) {
                      _invalidateMedia(ref);
                      _showMessage(pageContext, 'Video renamed');
                    }
                  } catch (error) {
                    if (pageContext.mounted) {
                      _showMessage(
                        pageContext,
                        'Could not rename video: $error',
                      );
                    }
                  }
                },
              ),
              _ActionTile(
                icon: Icons.share_rounded,
                title: 'Share',
                onTap: () async {
                  try {
                    await MediaShareService().share(media);
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                  } catch (error) {
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (pageContext.mounted) {
                      _showMessage(
                        pageContext,
                        'Could not share video: $error',
                      );
                    }
                  }
                },
              ),
              _ActionTile(
                icon: media.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                title: media.isFavorite
                    ? 'Remove from favorites'
                    : 'Add to favorites',
                onTap: () async {
                  try {
                    await repository.setFavorite(media.id, !media.isFavorite);
                    _invalidateMedia(ref);
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                  } catch (error) {
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (pageContext.mounted) {
                      _showMessage(
                        pageContext,
                        'Could not update favorite: $error',
                      );
                    }
                  }
                },
              ),
              const Divider(height: 12),
              if (playlists.isEmpty)
                const ListTile(
                  leading: Icon(Icons.playlist_add_rounded),
                  title: Text('Create a playlist first'),
                  dense: true,
                )
              else
                ...playlists.map(
                  (playlist) => _ActionTile(
                    icon: Icons.playlist_add_rounded,
                    title: 'Add to ${playlist.name}',
                    onTap: () async {
                      try {
                        await repository.addToPlaylist(playlist.id, media.id);
                        ref.invalidate(playlistsProvider);
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        if (pageContext.mounted) {
                          _showMessage(
                            pageContext,
                            'Added to ${playlist.name}',
                          );
                        }
                      } catch (error) {
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        if (pageContext.mounted) {
                          _showMessage(
                            pageContext,
                            'Could not add video: $error',
                          );
                        }
                      }
                    },
                  ),
                ),
              const Divider(height: 12),
              _ActionTile(
                icon: Icons.delete_outline_rounded,
                title: media.kind == MediaKind.stream
                    ? 'Remove stream'
                    : 'Delete video',
                destructive: true,
                onTap: () async {
                  final confirmed = await _confirmDelete(pageContext, media);
                  if (confirmed != true ||
                      !sheetContext.mounted ||
                      !pageContext.mounted) {
                    return;
                  }
                  Navigator.pop(sheetContext);
                  try {
                    await MediaDeleteService().delete(repository, media);
                    if (pageContext.mounted) {
                      _invalidateMedia(ref);
                      _showMessage(
                        pageContext,
                        media.kind == MediaKind.stream
                            ? 'Stream removed'
                            : 'Video deleted',
                      );
                    }
                  } catch (error) {
                    if (pageContext.mounted) {
                      _showMessage(
                        pageContext,
                        media.kind == MediaKind.stream
                            ? 'Could not remove stream: $error'
                            : 'Could not delete video: $error',
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<List<MediaItem>> _queueFor(
  MediaRepository repository,
  MediaItem current,
) async {
  final items = current.kind == MediaKind.stream
      ? await repository.getStreams()
      : await repository.getLibrary();
  return items;
}

Future<String?> _requestRename(
  BuildContext context,
  String currentTitle,
) async {
  final value = await showDialog<String>(
    context: context,
    builder: (_) => _RenameVideoDialog(currentTitle: currentTitle),
  );
  final title = value?.trim();
  return title == null || title.isEmpty ? null : title;
}

class _RenameVideoDialog extends StatefulWidget {
  const _RenameVideoDialog({required this.currentTitle});

  final String currentTitle;

  @override
  State<_RenameVideoDialog> createState() => _RenameVideoDialogState();
}

class _RenameVideoDialogState extends State<_RenameVideoDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentTitle);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename video'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 160,
        decoration: const InputDecoration(labelText: 'Video name'),
        onSubmitted: (value) => Navigator.pop(context, value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

Future<bool?> _confirmDelete(BuildContext context, MediaItem media) {
  final isStream = media.kind == MediaKind.stream;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(isStream ? 'Remove stream?' : 'Delete video?'),
      content: Text(
        isStream
            ? 'Remove "${media.title}" from your saved streams?'
            : 'This will permanently delete "${media.title}" from your device.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(isStream ? 'Remove' : 'Delete'),
        ),
      ],
    ),
  );
}

void _showMediaDetails(BuildContext context, MediaItem media) {
  final dimensions = media.width > 0 && media.height > 0
      ? '${media.width} × ${media.height}'
      : 'Unavailable';
  final size = media.sizeBytes > 0
      ? '${(media.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : 'Unavailable';
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(media.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailLine(
            label: 'Duration',
            value: formatDuration(media.durationMs),
          ),
          _DetailLine(label: 'Resolution', value: dimensions),
          _DetailLine(label: 'File size', value: size),
          _DetailLine(label: 'Location', value: media.folder),
          _DetailLine(
            label: 'Source',
            value: switch (media.kind) {
              MediaKind.device => 'Device library',
              MediaKind.file => 'Imported file',
              MediaKind.stream => 'Online stream',
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

void _invalidateMedia(WidgetRef ref) {
  ref.invalidate(mediaLibraryProvider);
  ref.invalidate(recentMediaProvider);
  ref.invalidate(favoriteMediaProvider);
  ref.invalidate(streamsProvider);
  ref.invalidate(playlistsProvider);
}

void _showMessage(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minLeadingWidth: 48,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          icon,
          color: destructive
              ? Theme.of(context).colorScheme.error
              : context.palette.textPrimary,
          size: 21,
        ),
      ),
      title: Text(
        title,
        style: destructive
            ? TextStyle(color: Theme.of(context).colorScheme.error)
            : null,
      ),
      dense: false,
      onTap: onTap,
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(child: Text(value, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}
