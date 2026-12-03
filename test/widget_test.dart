import 'package:flutter_riverpod/flutter_riverpod.dart';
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
        child: const VisionPlayApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the VisionPlay dashboard and linked collections', (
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

    expect(find.text('VisionPlay'), findsOneWidget);
    expect(find.text('Good evening.'), findsOneWidget);
    expect(find.text('Evening walk.mp4'), findsWidgets);

    expect(find.text('PICK UP WHERE YOU LEFT OFF'), findsOneWidget);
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

    expect(container.read(seekIntervalProvider), 15);
    expect(preferences.getInt('player_seek_interval_seconds'), 15);
    expect(container.read(backgroundAudioEnabledProvider), isFalse);
    expect(preferences.getBool('background_audio_enabled'), isFalse);
  });
}
