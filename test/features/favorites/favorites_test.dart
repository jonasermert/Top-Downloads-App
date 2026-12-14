import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/app.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/favorites/application/favorites_controller.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

const entry = ChartEntry(
  id: '123',
  name: 'Example',
  artistName: 'Creator',
  artworkUrl: '',
  url: 'https://apps.apple.com/app/id123',
  releaseDate: null,
  genres: [],
);
const missingId = ChartEntry(
  id: '',
  name: 'No ID',
  artistName: 'Creator',
  artworkUrl: '',
  url: '',
  releaseDate: null,
  genres: [],
);

void main() {
  group('FavoritesController', () {
    test('should persist entries by content type and ID and restore removal',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      final controller = container.read(favoritesControllerProvider.notifier);
      await controller.toggle('apps', entry);
      await controller.toggle('songs', entry);
      await controller.toggle('apps', missingId);
      expect(container.read(favoritesControllerProvider), hasLength(2));
      container.dispose();
      final restored = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      expect(restored.read(favoritesControllerProvider).map((f) => f.itemType),
          ['apps', 'songs']);
      expect(restored.read(favoritesControllerProvider).first.entry.url,
          entry.url);
      await restored
          .read(favoritesControllerProvider.notifier)
          .toggle('apps', entry);
      restored.dispose();
      final again = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      expect(again.read(favoritesControllerProvider).single.itemType, 'songs');
      again.dispose();
    });

    test('should ignore corrupt stored data', () async {
      SharedPreferences.setMockInitialValues({'favorites': '[{"id":42},null]'});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
      expect(container.read(favoritesControllerProvider), isEmpty);
      container.dispose();
    });

    testWidgets('should add and remove favorites and disable missing IDs',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        chartEntriesProvider.overrideWith((ref) async => [entry, missingId]),
      ], child: const TopDownloadsApp()));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<IconButton>(find.ancestor(
                  of: find.byTooltip('Favorite unavailable without Apple ID'),
                  matching: find.byType(IconButton)))
              .onPressed,
          isNull);
      await tester.tap(find.byTooltip('Add to favorites'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove from favorites'), findsOneWidget);
      await tester.tap(find.byTooltip('Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('Example'), findsOneWidget);
      expect(find.text('Creator'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove from favorites'));
      await tester.pumpAndSettle();
      expect(find.text('No favorites yet.'), findsOneWidget);
    });
  });
}
