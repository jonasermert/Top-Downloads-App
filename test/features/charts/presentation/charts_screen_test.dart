import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/app.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/settings/application/country_controller.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

void main() {
  testWidgets('shows chart data and switches between categories',
      (tester) async {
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
}
