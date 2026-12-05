import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/features/library/data/photo_library_service.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/library/presentation/media_actions.dart';
import 'package:vision_player/features/library/presentation/media_artwork.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _photoLibrary = PhotoLibraryService();
  bool _isScanning = false;
  bool _favoritesOnly = false;
  String? _folder;
  String _sort = 'Recent';
  PermissionState? _permission;
  String? _error;

  Future<void> _scanDeviceVideos() async {
    setState(() {
      _isScanning = true;
      _error = null;
    });
    try {
      final permission = await _photoLibrary.requestVideoAccess();
      if (!mounted) return;
      setState(() => _permission = permission);
      if (!permission.hasAccess) return;

      final items = await _photoLibrary.scanVideos();
      final repository = ref.read(mediaRepositoryProvider);
      await repository.upsertMediaBatch(items);
      ref.invalidate(mediaLibraryProvider);
      ref.invalidate(recentMediaProvider);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _importVideos() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'mp4',
        'm4v',
        'mov',
        'mkv',
        'avi',
        'webm',
        '3gp',
      ],
    );
    if (result.isEmpty || !mounted) return;
    final repository = ref.read(mediaRepositoryProvider);
    final service = _photoLibrary;
    var imported = 0;
    for (final picked in result) {
      await repository.upsertMedia(await service.importFile(picked));
      imported++;
    }
    if (!mounted) return;
    ref.invalidate(mediaLibraryProvider);
    if (imported == 0) {
      _showMessage('No accessible video files were selected.');
    } else {
      _showMessage('Added $imported ${imported == 1 ? 'video' : 'videos'}.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(mediaLibraryProvider);
    final palette = context.palette;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'YOUR COLLECTION',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.cyan),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'My library',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Videos on your device, all in one place.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    _RoundIconButton(
                      icon: Icons.refresh_rounded,
                      tooltip: 'Scan device videos',
                      onPressed: _isScanning ? null : _scanDeviceVideos,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _isScanning ? null : _importVideos,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Import videos'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: _isScanning ? null : _scanDeviceVideos,
                      child: _isScanning
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Find on device'),
                    ),
                  ],
                ),
                if (_permission != null && !_permission!.hasAccess) ...[
                  const SizedBox(height: 12),
                  _PermissionNotice(onOpenSettings: PhotoManager.openSetting),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _InlineError(message: _error!),
                ],
                const SizedBox(height: 22),
                TextField(
                  onChanged: (value) =>
                      ref.read(librarySearchProvider.notifier).update(value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search your videos',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: palette.backgroundSecondary,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: palette.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: palette.border),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                library.when(
                  loading: () => const SizedBox.shrink(),
                  error: (error, stack) => const SizedBox.shrink(),
                  data: (items) {
                    final folderItems = _favoritesOnly
                        ? items.where((item) => item.isFavorite).toList()
                        : items;
                    final folderCounts = <String, int>{};
                    for (final item in folderItems) {
                      folderCounts.update(
                        item.folder,
                        (count) => count + 1,
                        ifAbsent: () => 1,
                      );
                    }
                    final folders = folderCounts.keys.toList()
                      ..sort(
                        (a, b) => a.toLowerCase().compareTo(b.toLowerCase()),
                      );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _FilterChip(
                              label: 'All',
                              selected: !_favoritesOnly,
                              onSelected: () => setState(() {
                                _favoritesOnly = false;
                              }),
                            ),
                            _FilterChip(
                              label: 'Favorites',
                              selected: _favoritesOnly,
                              onSelected: () => setState(() {
                                _favoritesOnly = true;
                              }),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Sort videos',
                              onSelected: (sort) =>
                                  setState(() => _sort = sort),
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'Recent',
                                  child: Text('Recent'),
                                ),
                                PopupMenuItem(
                                  value: 'Name',
                                  child: Text('Name A–Z'),
                                ),
                                PopupMenuItem(
                                  value: 'Duration',
                                  child: Text('Duration'),
                                ),
                              ],
                              child: _FilterChip(
                                label: _sort,
                                selected: false,
                                onSelected: null,
                                icon: Icons.swap_vert_rounded,
                              ),
                            ),
                          ],
                        ),
                        if (folderItems.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Text(
                                'FOLDERS',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              const Spacer(),
                              Text(
                                '${folders.length} ${folders.length == 1 ? 'folder' : 'folders'}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 116,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: folders.length + 1,
                              separatorBuilder: (context, index) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  return _FolderCard(
                                    title: 'All videos',
                                    videoCount: folderItems.length,
                                    icon: Icons.video_library_rounded,
                                    selected: _folder == null,
                                    onTap: () => setState(() => _folder = null),
                                  );
                                }
                                final folder = folders[index - 1];
                                return _FolderCard(
                                  title: folder.isEmpty ? 'Unsorted' : folder,
                                  videoCount: folderCounts[folder]!,
                                  icon: folder.isEmpty
                                      ? Icons.folder_off_rounded
                                      : Icons.folder_rounded,
                                  selected: _folder == folder,
                                  onTap: () => setState(() => _folder = folder),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          library.when(
            loading: () => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, stack) => SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyLibrary(
                title: 'Could not load your library',
                message: error.toString(),
                action: _scanDeviceVideos,
                actionLabel: 'Try again',
              ),
            ),
            data: (items) {
              var filtered = items.where((item) {
                if (_favoritesOnly && !item.isFavorite) return false;
                if (_folder != null && item.folder != _folder) {
                  return false;
                }
                return true;
              }).toList();
              if (_sort == 'Name') {
                filtered.sort(
                  (a, b) =>
                      a.title.toLowerCase().compareTo(b.title.toLowerCase()),
                );
              } else if (_sort == 'Duration') {
                filtered.sort((a, b) => b.durationMs.compareTo(a.durationMs));
              }
              if (filtered.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyLibrary(
                    title: items.isEmpty
                        ? 'Your next watch starts here'
                        : 'No videos match',
                    message: items.isEmpty
                        ? 'Find videos already on your device or import a video file to get started.'
                        : 'Try another search, folder, or filter.',
                    action: items.isEmpty
                        ? _scanDeviceVideos
                        : () {
                            ref.read(librarySearchProvider.notifier).update('');
                            setState(() {
                              _favoritesOnly = false;
                              _folder = null;
                            });
                          },
                    actionLabel: items.isEmpty
                        ? 'Find my videos'
                        : 'Clear filters',
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                sliver: SliverGrid.builder(
                  itemCount: filtered.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisExtent: 215,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 18,
                  ),
                  itemBuilder: (context, index) => _LibraryVideoCard(
                    media: filtered[index],
                    onFavorite: () async {
                      final item = filtered[index];
                      await ref
                          .read(mediaRepositoryProvider)
                          .setFavorite(item.id, !item.isFavorite);
                      ref.invalidate(mediaLibraryProvider);
                      ref.invalidate(favoriteMediaProvider);
                    },
                    onMore: () =>
                        showMediaActions(context, ref, filtered[index]),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    required this.title,
    required this.videoCount,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final int videoCount;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final borderRadius = BorderRadius.circular(18);
    return SizedBox(
      width: 164,
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.blue.withValues(alpha: 0.1)
                  : palette.backgroundSecondary,
              borderRadius: borderRadius,
              border: Border.all(
                color: selected ? AppColors.blue : palette.border,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.blue.withValues(alpha: 0.16)
                              : palette.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          icon,
                          size: 19,
                          color: selected
                              ? AppColors.blue
                              : palette.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '$videoCount',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    videoCount == 1 ? 'video' : 'videos',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryVideoCard extends StatelessWidget {
  const _LibraryVideoCard({
    required this.media,
    required this.onFavorite,
    required this.onMore,
  });

  final MediaItem media;
  final VoidCallback onFavorite;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Material(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push('/player', extra: media),
                  child: MediaArtwork(media: media),
                ),
              ),
              Positioned(
                top: 7,
                right: 7,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _RoundIconButton(
                      icon: media.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      tooltip: media.isFavorite
                          ? 'Remove favorite'
                          : 'Add favorite',
                      onPressed: onFavorite,
                      compact: true,
                    ),
                    const SizedBox(width: 5),
                    _RoundIconButton(
                      icon: Icons.more_vert_rounded,
                      tooltip: 'More actions',
                      onPressed: onMore,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 9),
        Text(
          media.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 3),
        Text(
          media.durationMs > 0
              ? '${formatDuration(media.durationMs)} · ${media.width > 0 ? '${media.width}p' : media.folder}'
              : media.folder,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: BoxConstraints.tightFor(
        width: compact ? 34 : 44,
        height: compact ? 34 : 44,
      ),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: context.palette.backgroundSecondary.withValues(
          alpha: 0.9,
        ),
        foregroundColor: context.palette.textPrimary,
        side: BorderSide(
          color: context.palette.textSecondary.withValues(alpha: 0.22),
        ),
      ),
      icon: Icon(icon, size: compact ? 17 : 20),
    );
  }
}

class _PermissionNotice extends StatelessWidget {
  const _PermissionNotice({required this.onOpenSettings});

  final Future<void> Function() onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, color: AppColors.danger),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Allow video access to show device media. You can choose which videos to share.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          TextButton(onPressed: onOpenSettings, child: const Text('Settings')),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: const TextStyle(color: AppColors.danger, fontSize: 12),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: icon == null ? null : Icon(icon, size: 15),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      onPressed: onSelected,
      backgroundColor: selected
          ? AppColors.blue.withValues(alpha: 0.15)
          : context.palette.backgroundSecondary,
      side: BorderSide(
        color: selected
            ? AppColors.blue.withValues(alpha: 0.5)
            : context.palette.border,
      ),
      labelStyle: TextStyle(
        color: selected ? AppColors.blue : context.palette.textSecondary,
        fontSize: 12,
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({
    required this.title,
    required this.message,
    required this.action,
    required this.actionLabel,
  });

  final String title;
  final String message;
  final VoidCallback action;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(34, 20, 34, 80),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.blue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.video_library_outlined,
              color: AppColors.cyan,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          OutlinedButton(onPressed: action, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
