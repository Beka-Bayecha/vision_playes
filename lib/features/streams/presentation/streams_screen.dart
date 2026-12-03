import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/library/presentation/media_artwork.dart';

class StreamsScreen extends ConsumerWidget {
  const StreamsScreen({super.key});

  Future<void> _addStream(BuildContext context, WidgetRef ref) async {
    var title = '';
    var url = '';
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<MediaItem>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a direct stream'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Name'),
                textCapitalization: TextCapitalization.sentences,
                onChanged: (value) => title = value,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a name for this stream.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'HTTPS video URL',
                  hintText: 'https://example.com/video.mp4',
                ),
                keyboardType: TextInputType.url,
                onChanged: (value) => url = value,
                validator: (value) {
                  final uri = Uri.tryParse(value?.trim() ?? '');
                  if (uri == null ||
                      uri.scheme != 'https' ||
                      uri.host.isEmpty ||
                      !(uri.path.toLowerCase().endsWith('.mp4') ||
                          uri.path.toLowerCase().endsWith('.m3u8'))) {
                    return 'Use an HTTPS direct .mp4 or .m3u8 URL.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Text(
                'Only add streams you are authorized to access. Protected platform links and DRM bypass are not supported.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              final uri = Uri.parse(url.trim());
              Navigator.pop(
                context,
                MediaItem(
                  id: 'stream:${uri.toString()}',
                  title: title.trim(),
                  source: uri.toString(),
                  kind: MediaKind.stream,
                  folder: 'Online streams',
                  addedAt: DateTime.now().millisecondsSinceEpoch,
                ),
              );
            },
            child: const Text('Save stream'),
          ),
        ],
      ),
    );
    if (result == null) return;
    await ref.read(mediaRepositoryProvider).upsertMedia(result);
    ref.invalidate(streamsProvider);
    ref.invalidate(mediaLibraryProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streams = ref.watch(streamsProvider);
    final palette = context.palette;
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
            sliver: SliverList.list(
              children: [
                Text(
                  'YOUR STREAMS',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: AppColors.cyan),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Watch online.',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    IconButton.filled(
                      tooltip: 'Add a direct stream',
                      onPressed: () => _addStream(context, ref),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Save MP4 and HLS links you are authorized to watch.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.backgroundSecondary,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.cyan,
                        size: 20,
                      ),
                      SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          'VisionPlay plays direct video URLs only. No platform scraping or DRM circumvention.',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          streams.when(
            loading: () => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, stack) => SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('Could not load streams: $error')),
            ),
            data: (items) => items.isEmpty
                ? SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.wifi_tethering_rounded,
                            color: AppColors.cyan,
                            size: 42,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Your links, ready to play',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Add an authorized direct MP4 or HLS link to get started.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: () => _addStream(context, ref),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add stream'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    sliver: SliverList.separated(
                      itemCount: items.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) => _StreamTile(
                        media: items[index],
                        onRemove: () async {
                          await ref
                              .read(mediaRepositoryProvider)
                              .deleteMedia(items[index].id);
                          ref.invalidate(streamsProvider);
                          ref.invalidate(mediaLibraryProvider);
                        },
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StreamTile extends StatelessWidget {
  const _StreamTile({required this.media, required this.onRemove});

  final MediaItem media;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.backgroundSecondary,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => context.push('/player', extra: media),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: 66,
                child: MediaArtwork(media: media, borderRadius: 12),
              ),
              const SizedBox(width: 13),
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
                      Uri.tryParse(media.source)?.path.endsWith('.m3u8') == true
                          ? 'HLS stream'
                          : 'MP4 stream',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      media.source,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Stream options',
                onSelected: (value) {
                  if (value == 'remove') onRemove();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'remove', child: Text('Remove stream')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
