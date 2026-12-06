import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/main.dart';

import 'support/memory_media_repository.dart';

void main() {
  late MemoryMediaRepository repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = MemoryMediaRepository();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mediaRepositoryProvider.overrideWithValue(repository),
          sharedPreferencesProvider.overrideWithValue(preferences),
        ],
        child: const VidoApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('opens the dashboard without a second logo splash', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byKey(const ValueKey('opening-logo')), findsNothing);
    expect(find.text('Good evening.'), findsOneWidget);
  });

  testWidgets('shows the Vido dashboard and linked collections', (
    tester,
  ) async {
    repository.media['recent'] = MediaItem(
      id: 'recent',
      title: 'Evening walk.mp4',
      source: 'https://media.example/evening.mp4',
      kind: MediaKind.stream,
      durationMs: 120000,
      positionMs: 35000,
      lastPlayedAt: 100,
      isFavorite: true,
    );
    await pumpApp(tester);
    expect(find.text('Vido'), findsOneWidget);
    expect(find.text('VisionPlay'), findsNothing);
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'Vido logo',
      ),
      findsOneWidget,
    );
    expect(find.text('Good evening.'), findsOneWidget);
    expect(find.text('Evening walk.mp4'), findsWidgets);

    expect(find.text('YOUR PERSONAL CINEMA'), findsNothing);
    expect(find.text('YOUR PRIVATE CINEMA'), findsNothing);
    expect(find.text('CONTINUE WATCHING'), findsNothing);
    expect(find.text('Pick up right where you left off.'), findsNothing);
    expect(find.text('PICK UP WHERE YOU LEFT OFF'), findsNothing);
    expect(find.text('RESUME WATCHING'), findsOneWidget);
    expect(find.text('Resume watching'), findsOneWidget);

    final count = tester.widget<Text>(find.text('0'));
    final videosLabel = tester.widget<Text>(find.text('VIDEOS'));
    expect(count.style?.color, videosLabel.style?.color);
    expect(count.style?.fontWeight, FontWeight.w700);
  });

  testWidgets('home video menu confirms before deleting an imported video', (
    tester,
  ) async {
    repository.media['delete-file'] = MediaItem(
      id: 'delete-file',
      title: 'Clip to delete.mp4',
      source: 'not-present-file',
      kind: MediaKind.file,
      lastPlayedAt: 100,
    );
    await pumpApp(tester);

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    final moreActions = find.byTooltip('More actions').first;
    await tester.ensureVisible(moreActions);
    await tester.tap(moreActions);
    await tester.pumpAndSettle();
    expect(find.text('Delete video'), findsOneWidget);
    final deleteAction = find.text('Delete video');
    await tester.ensureVisible(deleteAction);
    await tester.pumpAndSettle();
    await tester.tap(deleteAction);
    await tester.pumpAndSettle();

    expect(find.text('Delete video?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Delete video?'), findsNothing);
    expect(repository.media.containsKey('delete-file'), isTrue);
  });

  testWidgets('bottom navigation opens the saved streams section', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('Streams'));
    await tester.pumpAndSettle();

    expect(find.text('Watch online.'), findsOneWidget);
    expect(find.text('Your links, ready to play'), findsOneWidget);
  });

  testWidgets('library exposes device discovery and video import', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();

    expect(find.text('My library'), findsOneWidget);
    expect(find.text('Import videos'), findsOneWidget);
    expect(find.text('Find my videos'), findsOneWidget);
  });

  testWidgets('library folders show video counts and filter their videos', (
    tester,
  ) async {
    repository.media['camera-1'] = MediaItem(
      id: 'camera-1',
      title: 'Camera clip one.mp4',
      source: 'camera-1',
      kind: MediaKind.file,
      folder: 'Camera',
      lastPlayedAt: 100,
    );
    repository.media['camera-2'] = MediaItem(
      id: 'camera-2',
      title: 'Camera clip two.mp4',
      source: 'camera-2',
      kind: MediaKind.file,
      folder: 'Camera',
    );
    repository.media['downloads-1'] = MediaItem(
      id: 'downloads-1',
      title: 'Downloaded clip.mp4',
      source: 'downloads-1',
      kind: MediaKind.file,
      folder: 'Downloads',
    );

    await pumpApp(tester);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();

    final foldersCategory = find.text('Folders').first;
    await tester.ensureVisible(foldersCategory);
    await tester.tap(foldersCategory);
    await tester.pumpAndSettle();
    expect(find.text('FOLDERS'), findsOneWidget);
    expect(find.text('2 videos'), findsOneWidget);
    final cameraFolder = find.text('Camera').first;
    await tester.ensureVisible(cameraFolder);
    await tester.pumpAndSettle();
    await tester.tap(cameraFolder);
    await tester.pumpAndSettle();

    expect(find.text('Camera clip one.mp4'), findsOneWidget);
    expect(find.text('Camera clip two.mp4'), findsOneWidget);
    expect(find.text('Downloaded clip.mp4'), findsNothing);

    final recentCategory = find.text('Recent').first;
    await tester.ensureVisible(recentCategory);
    await tester.tap(recentCategory);
    await tester.pumpAndSettle();
    expect(find.text('Camera clip one.mp4'), findsOneWidget);
    expect(find.text('Camera clip two.mp4'), findsNothing);
    expect(find.text('Downloaded clip.mp4'), findsNothing);
  });

  testWidgets('library sort menu offers every modern sort order', (
    tester,
  ) async {
    repository.media['sort-one'] = const MediaItem(
      id: 'sort-one',
      title: 'Alpha.mp4',
      source: 'sort-one',
      kind: MediaKind.file,
    );
    repository.media['sort-two'] = const MediaItem(
      id: 'sort-two',
      title: 'Beta.mp4',
      source: 'sort-two',
      kind: MediaKind.file,
    );

    await pumpApp(tester);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    final sortButton = find.byTooltip('Sort videos');
    await tester.ensureVisible(sortButton);
    await tester.tap(sortButton);
    await tester.pumpAndSettle();

    expect(find.text('Name: A–Z'), findsOneWidget);
    expect(find.text('Name: Z–A'), findsOneWidget);
    expect(find.text('Date modified: newest'), findsOneWidget);
    expect(find.text('Date modified: oldest'), findsOneWidget);
    expect(find.text('Size: small to big'), findsOneWidget);
    expect(find.text('Size: big to small'), findsOneWidget);
    expect(find.text('Recently played'), findsOneWidget);

    await tester.tap(find.text('Name: Z–A'));
    await tester.pumpAndSettle();
    expect(find.text('Sort · Z–A'), findsOneWidget);
  });

  testWidgets('library rename action updates a device video title', (
    tester,
  ) async {
    repository.media['device-rename'] = MediaItem(
      id: 'device-rename',
      title: 'Original device video.mp4',
      source: 'device-rename-asset',
      kind: MediaKind.device,
      folder: 'Camera',
    );

    await pumpApp(tester);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    final moreActions = find.byTooltip('More actions');
    await tester.ensureVisible(moreActions);
    await tester.tap(moreActions);
    await tester.pumpAndSettle();
    final renameAction = find.text('Rename');
    await tester.ensureVisible(renameAction);
    await tester.tap(renameAction);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Renamed device video');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (repository.media['device-rename']?.title !=
              'Renamed device video' &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(repository.media['device-rename']?.title, 'Renamed device video');
    expect(find.text('Video renamed'), findsOneWidget);
  });

  testWidgets('can create a playlist from the playlists tab', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Playlists'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create playlist'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Road trip');
    await tester.tap(find.text('Create').last);
    await tester.pumpAndSettle();

    expect(find.text('Road trip'), findsOneWidget);
    expect(repository.playlists.values.single.name, 'Road trip');
  });

  testWidgets('settings persist appearance and gesture preferences', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light theme'));
    await tester.pumpAndSettle();

    expect(find.text('Default playback speed'), findsOneWidget);
    await tester.ensureVisible(find.text('Auto-play next video'));
    await tester.pumpAndSettle();
    expect(find.text('Auto-play next video'), findsOneWidget);
    expect(find.text('Keep screen on'), findsOneWidget);
    expect(repository.media, isEmpty);
  });

  testWidgets('changing language updates navigation and persists the choice', (
    tester,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    await pumpApp(tester);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Afaan Oromoo').last);
    await tester.pumpAndSettle();

    expect(find.text('Qindaa\'ina'), findsWidgets);
    expect(preferences.getString('app_language'), 'om');
  });

  test('seek and background audio preferences are persisted', () async {
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(container.dispose);

    await container.read(seekIntervalProvider.notifier).update(15);
    await container.read(backgroundAudioEnabledProvider.notifier).update(false);
    await container.read(autoPlayNextProvider.notifier).update(false);
    await container.read(keepScreenAwakeProvider.notifier).update(false);

    expect(container.read(seekIntervalProvider), 15);
    expect(preferences.getInt('player_seek_interval_seconds'), 15);
    expect(container.read(backgroundAudioEnabledProvider), isFalse);
    expect(preferences.getBool('background_audio_enabled'), isFalse);
    expect(container.read(autoPlayNextProvider), isFalse);
    expect(preferences.getBool('auto_play_next'), isFalse);
    expect(container.read(keepScreenAwakeProvider), isFalse);
    expect(preferences.getBool('keep_screen_awake'), isFalse);
  });
}
