import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/app.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/charts/presentation/widgets/chart_card.dart';
import 'package:top_downloads/src/features/settings/application/country_controller.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

void main() {
  testWidgets('filters loaded ranks and comparisons, including offline',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    const first = ChartEntry(
        id: '1',
        name: 'Alpha',
        artistName: 'Studio One',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: ['Games']);
    const second = ChartEntry(
        id: '2',
        name: 'Beta',
        artistName: 'Studio Two',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: ['Music']);
    var data = [second, first];
    var offline = false;
    var requests = 0;
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      chartEntriesProvider.overrideWith((ref) async {
        ref.watch(chartCategoryProvider);
        requests++;
        if (offline) throw Exception('offline');
        return data;
      }),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const TopDownloadsApp()));
    await tester.pumpAndSettle();
    data = [first, second];
    container.invalidate(chartEntriesProvider);
    await tester.pumpAndSettle();
    final beforeFiltering = requests;
    expect(find.text('Search and filter only the loaded Top 10 chart.'),
        findsOneWidget);
    await tester.enterText(find.byType(TextField), ' STUDIO TWO ');
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsNothing);
    expect(tester.widget<ChartCard>(find.byType(ChartCard)).rank, 2);
    expect(find.text('↓ 1'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Games').last);
    await tester.pumpAndSettle();
    expect(
        find.text('No matches. Try another search or genre.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pumpAndSettle();
    expect(tester.widget<ChartCard>(find.byType(ChartCard)).rank, 1);
    expect(find.text('↑ 1'), findsOneWidget);
    expect(requests, beforeFiltering);
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();
    expect(find.text('Current rank: 1'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    offline = true;
    container.invalidate(chartEntriesProvider);
    await tester.pumpAndSettle();
    expect(find.textContaining('stale cached charts'), findsOneWidget);
    expect(tester.widget<ChartCard>(find.byType(ChartCard)).rank, 1);
    expect(find.text('↑ 1'), findsOneWidget);
    offline = false;
    await tester.tap(find.text('Songs'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text ?? '',
        '');
    expect(find.byType(ChartCard), findsNWidgets(2));
    expect(find.text('All genres'), findsOneWidget);
  });
  testWidgets('shows chart data and switches between categories',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    const entries = [
      ChartEntry(
        id: '1',
        name: 'Example App',
        artistName: 'Jonas Studio',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: ['Utilities'],
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          chartEntriesProvider.overrideWith((ref) async => entries),
        ],
        child: const TopDownloadsApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Example App'), findsOneWidget);
    expect(find.text('Top 10'), findsOneWidget);
    expect(find.byIcon(Icons.apps_rounded), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.text('Songs'));
    await tester.pumpAndSettle();

    expect(find.text('Songs'), findsWidgets);
    expect(find.byIcon(Icons.music_note_rounded), findsWidgets);
  });

  testWidgets('selecting a country updates the selection and persists it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      chartEntriesProvider.overrideWith((ref) async => []),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const TopDownloadsApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<ChartCountry>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Germany').last);
    await tester.pumpAndSettle();
    expect(container.read(countryControllerProvider), ChartCountry.de);
    expect(preferences.getString('chart_country'), 'de');
    expect(find.text('Germany'), findsOneWidget);
  });
  testWidgets('shows stale cache and clears the warning after recovery',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    var offline = false;
    const entry = ChartEntry(
      id: '1',
      name: 'Cached app',
      artistName: 'Artist',
      artworkUrl: '',
      url: '',
      releaseDate: null,
      genres: [],
    );
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      chartEntriesProvider.overrideWith((ref) async {
        if (offline) throw Exception('network failure');
        return [entry];
      }),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const TopDownloadsApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Cached app'), findsOneWidget);
    expect(find.textContaining('stale cached charts'), findsNothing);
    offline = true;
    container.invalidate(chartEntriesProvider);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    expect(container.read(chartResultProvider).value?.cachedAt, isNotNull);
    await tester.pumpAndSettle();
    expect(find.text('Cached app'), findsOneWidget);
    expect(find.textContaining('stale cached charts. Last fetched:'),
        findsOneWidget);
    offline = false;
    container.invalidate(chartEntriesProvider);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('Cached app'), findsOneWidget);
    expect(find.textContaining('stale cached charts'), findsNothing);
  });

  testWidgets('refresh shows rank changes and retains them offline',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    const first = ChartEntry(
        id: '1',
        name: 'First',
        artistName: 'Artist',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: []);
    const second = ChartEntry(
        id: '2',
        name: 'Second',
        artistName: 'Artist',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: []);
    var entries = [first, second];
    var offline = false;
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      chartEntriesProvider.overrideWith((ref) async {
        if (offline) throw Exception('offline');
        return entries;
      }),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const TopDownloadsApp()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rank comparison:'), findsNothing);
    entries = [second, first];
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await tester.pumpAndSettle();
    expect(find.text('↑ 1'), findsOneWidget);
    expect(find.text('↓ 1'), findsOneWidget);
    expect(find.textContaining('Rank comparison:'), findsOneWidget);
    offline = true;
    container.invalidate(chartEntriesProvider);
    await tester.pumpAndSettle();
    expect(find.textContaining('stale cached charts'), findsOneWidget);
    expect(find.text('↑ 1'), findsOneWidget);
    expect(find.text('↓ 1'), findsOneWidget);
  });
}
