import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vision_player/features/home/presentation/home_screen.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/library/presentation/library_screen.dart';
import 'package:vision_player/features/player/presentation/player_screen.dart';
import 'package:vision_player/features/player/presentation/trim_screen.dart';
import 'package:vision_player/features/player/domain/player_route_args.dart';
import 'package:vision_player/features/player/domain/trim_route_args.dart';
import 'package:vision_player/features/playlists/presentation/playlist_detail_screen.dart';
import 'package:vision_player/features/playlists/presentation/playlists_screen.dart';
import 'package:vision_player/features/settings/presentation/settings_screen.dart';
import 'package:vision_player/features/streams/presentation/streams_screen.dart';
import 'package:vision_player/core/localization/app_strings.dart';
import 'package:vision_player/core/providers/app_providers.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            VisionPlayNavigationShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (context, state) => const LibraryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/streams',
                builder: (context, state) => const StreamsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/playlists',
                builder: (context, state) => const PlaylistsScreen(),
                routes: [
                  GoRoute(
                    path: ':playlistId',
                    builder: (context, state) => PlaylistDetailScreen(
                      playlistId: int.parse(
                        state.pathParameters['playlistId']!,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/player',
        builder: (context, state) {
          final media = state.extra;
          if (media is PlayerRouteArguments) {
            return PlayerScreen(
              media: media.media,
              queue: media.queue,
              startInAudioOnly: media.startInAudioOnly,
            );
          }
          if (media is! MediaItem) return const _InvalidPlayerRoute();
          return PlayerScreen(media: media);
        },
      ),
      GoRoute(
        path: '/trim',
        builder: (context, state) {
          final arguments = state.extra;
          if (arguments is! TrimRouteArguments) {
            return const _InvalidPlayerRoute();
          }
          return TrimScreen(arguments: arguments);
        },
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class VisionPlayNavigationShell extends ConsumerWidget {
  const VisionPlayNavigationShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: const Icon(Icons.home_rounded),
        label: appText(language, AppText.home),
      ),
      NavigationDestination(
        icon: const Icon(Icons.video_library_outlined),
        selectedIcon: const Icon(Icons.video_library_rounded),
        label: appText(language, AppText.library),
      ),
      NavigationDestination(
        icon: const Icon(Icons.link_rounded),
        selectedIcon: const Icon(Icons.link_rounded),
        label: appText(language, AppText.streams),
      ),
      NavigationDestination(
        icon: const Icon(Icons.playlist_play_rounded),
        selectedIcon: const Icon(Icons.playlist_play_rounded),
        label: appText(language, AppText.playlists),
      ),
      NavigationDestination(
        icon: const Icon(Icons.settings_outlined),
        selectedIcon: const Icon(Icons.settings_rounded),
        label: appText(language, AppText.settings),
      ),
    ];
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        destinations: destinations,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}

class _InvalidPlayerRoute extends StatelessWidget {
  const _InvalidPlayerRoute();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Choose a video from your library to play.'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.go('/library'),
              child: const Text('Open library'),
            ),
          ],
        ),
      ),
    );
  }
}
