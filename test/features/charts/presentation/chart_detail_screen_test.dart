import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/app.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/data/chart_cache.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

void main() {
  testWidgets('comparison is reachable from details without changing its rank',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    const item = ChartEntry(
        id: '1',
        name: 'Selected entry',
        artistName: 'Artist',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: []);
    const other = ChartEntry(
        id: '2',
        name: 'Other',
        artistName: 'Artist',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: []);
    await tester.pumpWidget(ProviderScope(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      chartEntriesProvider.overrideWith((ref) async => [item]),
      countryChartProvider((ChartCountry.de, ChartCategory.freeApps, 10))
          .overrideWith((ref) async => const ChartResult([other, item])),
    ], child: const TopDownloadsApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selected entry'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Germany'));
    await tester.tap(find.text('Germany'));
    await tester.pumpAndSettle();
    expect(find.text('Germany: Rank 2'), findsOneWidget);
    expect(find.text('Current rank: 1'), findsOneWidget);
    expect(find.text('Local successful fetches · Top 10 · gaps mean unknown'),
        findsOneWidget);
  });
  Future<void> showChart(WidgetTester tester, ChartEntry entry) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      chartEntriesProvider.overrideWith((ref) async => [entry]),
    ], child: const TopDownloadsApp()));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'navigates to complete details and back, independently of favorite',
      (tester) async {
    final entry = ChartEntry(
      id: '1',
      name: 'A complete title that should not be truncated on the details page',
      artistName: 'Example developer',
      artworkUrl: '',
      url: 'https://apps.apple.com/app/id1',
      releaseDate: DateTime(2024, 2, 3),
      genres: const ['Utilities', 'Productivity'],
    );
    await showChart(tester, entry);
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Chart details'), findsNothing);
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    await tester.tap(find.text(entry.name));
    await tester.pumpAndSettle();
    expect(find.text('Chart details'), findsOneWidget);
    expect(find.text(entry.name), findsOneWidget);
    expect(tester.widget<Text>(find.text(entry.name)).maxLines, isNull);
    expect(find.text('Example developer'), findsOneWidget);
    expect(find.text('Current rank: 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('rank-history-graph')), findsOneWidget);
    expect(find.text('Local successful fetches · Top 10 · gaps mean unknown'),
        findsOneWidget);
    expect(find.text('Genres: Utilities, Productivity'), findsOneWidget);
    expect(find.text('Release date: 2024-02-03'), findsOneWidget);
    expect(find.text('Open in Apple Store'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove from favorites'));
    await tester.pumpAndSettle();
    expect(find.text('Chart details'), findsNothing);
    expect(find.byTooltip('Add to favorites'), findsOneWidget);
  });

  testWidgets('handles missing data and still navigates without a store link',
      (tester) async {
    const entry = ChartEntry(
        id: '',
        name: '',
        artistName: '',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: []);
    await showChart(tester, entry);
    await tester.tap(find.byType(Card).last);
    await tester.pumpAndSettle();
    expect(find.text('Unknown title'), findsOneWidget);
    expect(find.text('Unknown artist'), findsOneWidget);
    expect(
        find.text('No rank history available for this entry.'), findsOneWidget);
    expect(find.text('Genres: Not available'), findsOneWidget);
    expect(find.text('Release date: Not available'), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    expect(find.text('Store link not available'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
  });

  testWidgets('reports invalid and unavailable store links', (tester) async {
    const entry = ChartEntry(
        id: '1',
        name: 'Bad link',
        artistName: 'Artist',
        artworkUrl: '',
        url: 'not a valid url',
        releaseDate: null,
        genres: []);
    await showChart(tester, entry);
    await tester.tap(find.text('Bad link'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open in Apple Store'));
    await tester.pump();
    expect(find.text('The store link could not be opened.'), findsOneWidget);
  });

  testWidgets('reports a platform failure opening a valid link',
      (tester) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => false);
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    const entry = ChartEntry(
        id: '1',
        name: 'Valid link',
        artistName: 'Artist',
        artworkUrl: '',
        url: 'https://apps.apple.com/app/id1',
        releaseDate: null,
        genres: []);
    await showChart(tester, entry);
    await tester.tap(find.text('Valid link'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open in Apple Store'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('The store link could not be opened.'), findsOneWidget);
  });
}
