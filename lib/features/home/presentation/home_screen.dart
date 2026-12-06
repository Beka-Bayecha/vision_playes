import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/theme/app_theme.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/library/presentation/media_actions.dart';
import 'package:vision_player/features/library/presentation/media_artwork.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentMediaProvider);
    final favorites = ref.watch(favoriteMediaProvider);
    final library = ref.watch(mediaLibraryProvider);
    final palette = context.palette;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 17, 20, 28),
            sliver: SliverList.list(
              children: [
                _TopBar(
                  onSearch: () => context.go('/library'),
                  onSettings: () => context.go('/settings'),
                ),
                const SizedBox(height: 27),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'YOUR PERSONAL CINEMA',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.cyan),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Good evening.',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'The next great watch is right here.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    library.maybeWhen(
                      data: (items) => _LibraryCount(count: items.length),
                      orElse: () => const SizedBox.shrink(),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                recent.when(
                  loading: () => const _FeaturedLoading(),
                  error: (error, stack) => _FeaturedCard(
                    title: 'Your videos. Your streams.',
                    subtitle: 'A better place for every video.',
                    eyebrow: 'WELCOME TO VISIONPLAY',
                    media: null,
                    onTap: () => context.go('/library'),
                  ),
                  data: (items) {
                    final resumable = items.where((item) => item.isResumable);
                    final featured = resumable.isNotEmpty
                        ? resumable.first
                        : (items.isNotEmpty ? items.first : null);
                    return _FeaturedCard(
                      title: featured?.title ?? 'Your videos. Your streams.',
                      subtitle: featured != null
                          ? featured.isResumable
                                ? 'Pick up right where you left off.'
                                : 'Recently played. Ready when you are.'
                          : 'A better place for every video.',
                      eyebrow: (featured?.isResumable ?? false)
                          ? 'CONTINUE WATCHING'
                          : 'YOUR PRIVATE CINEMA',
                      media: featured,
                      onTap: () {
                        if (featured == null) {
                          context.go('/library');
                        } else {
                          context.push('/player', extra: featured);
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 25),
                Text(
                  'PICK UP WHERE YOU LEFT OFF',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 11),
                recent.when(
                  loading: () => const _RailLoading(),
                  error: (error, stack) => _EmptyRail(
                    icon: Icons.history_rounded,
                    title: 'Your watch history lives here',
                    subtitle:
                        'Play a video and it will appear in this section.',
                  ),
                  data: (items) {
                    final resumable = items.where((item) => item.isResumable);
                    return resumable.isEmpty
                        ? const _EmptyRail(
                            icon: Icons.play_circle_outline_rounded,
                            title: 'A little room for your next watch',
                            subtitle: 'Your progress is saved automatically as you play.',
                          )
                        : _MediaRail(
                            items: resumable.take(8).toList(),
                            onMore: (media) =>
                                showMediaActions(context, ref, media),
                          );
                  },
                ),
                const SizedBox(height: 25),
                _SectionHeading(
                  title: 'Recently played',
                  action: 'View library',
                  onTap: () => context.go('/library'),
                ),
                const SizedBox(height: 11),
                recent.when(
                  loading: () => const _RailLoading(),
                  error: (error, stack) => const SizedBox.shrink(),
                  data: (items) => items.isEmpty
                      ? const _EmptyRail(
                          icon: Icons.history_rounded,
                          title: 'Your recent videos will show here',
                          subtitle: 'Start with something from your library.',
                        )
                      : _MediaRail(
                          items: items.take(10).toList(),
                          onMore: (media) =>
                              showMediaActions(context, ref, media),
                        ),
                ),
                const SizedBox(height: 25),
                _SectionHeading(
                  title: 'Favorites',
                  action: 'See all',
                  onTap: () => context.go('/library'),
                ),
                const SizedBox(height: 11),
                favorites.when(
                  loading: () => const _RailLoading(),
                  error: (error, stack) => const SizedBox.shrink(),
                  data: (items) => items.isEmpty
                      ? const _EmptyRail(
                          icon: Icons.favorite_border_rounded,
                          title: 'Keep your favorites close',
                          subtitle:
                              'Tap the heart on any video to save it here.',
                        )
                      : _MediaRail(
                          items: items.take(10).toList(),
                          onMore: (media) =>
                              showMediaActions(context, ref, media),
                        ),
                ),
                const SizedBox(height: 25),
                _SectionHeading(
                  title: 'Your space',
                  action: 'Settings',
                  onTap: () => context.go('/settings'),
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(
                      child: _QuickCard(
                        icon: Icons.video_library_rounded,
                        title: 'Library',
                        detail: 'Videos on your device',
                        onTap: () => context.go('/library'),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: _QuickCard(
                        icon: Icons.link_rounded,
                        title: 'Streams',
                        detail: 'Authorized direct links',
                        onTap: () => context.go('/streams'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(
                      child: _QuickCard(
                        icon: Icons.playlist_play_rounded,
                        title: 'Playlists',
                        detail: 'Curate your watchlist',
                        onTap: () => context.go('/playlists'),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: _QuickCard(
                        icon: Icons.tune_rounded,
                        title: 'Preferences',
                        detail: 'Make it yours',
                        onTap: () => context.go('/settings'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Center(
                  child: Text(
                    'VISIONPLAY  ·  YOUR VIDEOS. YOUR STREAMS. ONE PLAYER.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.textSecondary.withValues(alpha: 0.65),
                      fontSize: 9,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onSearch, required this.onSettings});

  final VoidCallback onSearch;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const _AnimatedBrandLogo(),
        const SizedBox(width: 11),
        Text(
          'VisionPlay',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontSize: 20, letterSpacing: -0.5),
        ),
        const Spacer(),
        IconButton(
          tooltip: 'Search videos',
          onPressed: onSearch,
          icon: const Icon(Icons.search_rounded),
        ),
        IconButton(
          tooltip: 'Settings',
          onPressed: onSettings,
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
    );
  }
}

class _AnimatedBrandLogo extends StatefulWidget {
  const _AnimatedBrandLogo();

  @override
  State<_AnimatedBrandLogo> createState() => _AnimatedBrandLogoState();
}

class _AnimatedBrandLogoState extends State<_AnimatedBrandLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..forward();

  late final Animation<double> _scale = Tween<double>(
    begin: 0.62,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

  late final Animation<double> _rotation = Tween<double>(
    begin: -0.16,
    end: 0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'VisionPlay logo',
      container: true,
      child: AnimatedBuilder(
        animation: _controller,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SvgPicture.asset(
            'assets/vido_logo_icon.svg',
            width: 48,
            height: 48,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
        ),
        builder: (context, child) => Transform.rotate(
          angle: _rotation.value,
          child: Transform.scale(scale: _scale.value, child: child),
        ),
      ),
    );
  }
}

class _LibraryCount extends StatelessWidget {
  const _LibraryCount({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: context.palette.backgroundSecondary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: AppColors.cyan, fontSize: 17),
          ),
          Text('VIDEOS', style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.media,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String eyebrow;
  final MediaItem? media;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 246,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (media != null)
                MediaArtwork(media: media!, borderRadius: 0)
              else
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF143D70),
                        Color(0xFF142341),
                        Color(0xFF111B2C),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.08),
                      Colors.black.withValues(alpha: 0.18),
                      Colors.black.withValues(alpha: 0.88),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.35, 1],
                  ),
                ),
              ),
              Positioned(
                top: -64,
                right: -24,
                child: Container(
                  width: 188,
                  height: 188,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.cyan.withValues(alpha: 0.17),
                      width: 25,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(21),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: AppColors.cyan.withValues(alpha: 0.26),
                        ),
                      ),
                      child: Text(
                        eyebrow,
                        style: const TextStyle(
                          color: AppColors.cyan,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(height: 11),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(color: Colors.white, fontSize: 24),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(
                          Icons.play_circle_fill_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          media == null ? 'Explore videos' : 'Resume watching',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        if (media?.isResumable ?? false)
                          Text(
                            '${((media!.positionMs / media!.durationMs) * 100).round()}% watched',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.action,
    required this.onTap,
  });

  final String title;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        TextButton(
          onPressed: onTap,
          child: Text(
            action,
            style: const TextStyle(color: AppColors.cyan, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _MediaRail extends ConsumerWidget {
  const _MediaRail({required this.items, required this.onMore});

  final List<MediaItem> items;
  final ValueChanged<MediaItem> onMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 172,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final media = items[index];
          return SizedBox(
            width: 152,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Material(
                          color: context.palette.surface,
                          borderRadius: BorderRadius.circular(15),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => context.push('/player', extra: media),
                            child: MediaArtwork(media: media),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: IconButton(
                          tooltip: 'More actions',
                          onPressed: () => onMore(media),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(32, 32),
                            maximumSize: const Size(32, 32),
                            padding: EdgeInsets.zero,
                          ),
                          icon: const Icon(Icons.more_horiz_rounded, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  media.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 12),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EmptyRail extends StatelessWidget {
  const _EmptyRail({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: context.palette.backgroundSecondary,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.blue.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: AppColors.cyan, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RailLoading extends StatelessWidget {
  const _RailLoading();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: Center(
        child: LinearProgressIndicator(
          color: AppColors.blue,
          backgroundColor: context.palette.surface,
        ),
      ),
    );
  }
}

class _FeaturedLoading extends StatelessWidget {
  const _FeaturedLoading();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 246,
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Center(
        child: CircularProgressIndicator(color: AppColors.cyan),
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.backgroundSecondary,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: context.palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.cyan, size: 21),
              const SizedBox(height: 11),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 3),
              Text(detail, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}
