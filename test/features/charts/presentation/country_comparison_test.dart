import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/data/chart_cache.dart';
import 'package:top_downloads/src/features/charts/data/charts_repository.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/charts/presentation/widgets/country_comparison.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

ChartEntry entry(String id) => ChartEntry(
    id: id,
    name: id,
    artistName: '',
    artworkUrl: '',
    url: '',
    releaseDate: null,
    genres: const []);

class TestRepository extends ChartsRepository {
  final requests = <(ChartCountry, ChartCategory, int)>[];
  final pending = Completer<List<ChartEntry>>();

  @override
  Future<List<ChartEntry>> fetchChart(
      {required ChartCountry country,
      required ChartCategory category,
      required int limit}) {
    requests.add((country, category, limit));
    if (country == ChartCountry.de) return pending.future;
    if (country == ChartCountry.at) return Future.value([entry('other')]);
    return Future.error(Exception('network failure'));
  }
}

void main() {
  test('matches only unique IDs and never infers absence from incomplete IDs',
      () {
    expect(countryRank([entry('x'), entry('1')], '1', 10).rank, 2);
    expect(countryRank([entry('x')], '1', 10).kind, CountryRankKind.absent);
    expect(countryRank([entry('1'), entry('1')], '1', 10).kind,
        CountryRankKind.unknown);
    expect(countryRank([entry('')], '1', 10).kind, CountryRankKind.unknown);
    expect(countryRank([entry('x'), entry('x')], '1', 10).kind,
        CountryRankKind.unknown);
    expect(countryRank([entry('1')], '', 10).kind, CountryRankKind.unknown);
    expect(countryRank([entry('x'), entry('1')], '1', 1).kind,
        CountryRankKind.absent);
  });

  testWidgets('independent loading, results, errors and matching offline cache',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cache = ChartCache(prefs, clock: () => DateTime.utc(2026, 1, 2));
    await cache.load(
        country: ChartCountry.ch,
        category: ChartCategory.songs,
        limit: 25,
        fetch: () async => [entry('1')]);
    final repo = TestRepository();
    addTearDown(repo.close);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          chartsRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
            home: Scaffold(
                body: SingleChildScrollView(
                    child: CountryComparison(
                        id: '1',
                        category: ChartCategory.songs,
                        limit: 25,
                        identityUnique: true))))));
    for (final country in ChartCountry.values) {
      await tester.tap(find.text(country.label));
      await tester.pump();
    }
    await tester.pump();
    expect(find.text('Germany: Loading…'), findsOneWidget);
    expect(find.text('Austria: Not in loaded Top 25'), findsOneWidget);
    expect(find.textContaining('Switzerland: Rank 1\nOffline: cached'),
        findsOneWidget);
    expect(find.textContaining('2026-01-02'), findsOneWidget);
    expect(find.textContaining('United States: Error:'), findsOneWidget);
    expect(
        repo.requests,
        containsAll(
            ChartCountry.values.map((c) => (c, ChartCategory.songs, 25))));
    repo.pending.complete([entry('x'), entry('1')]);
    await tester.pumpAndSettle();
    expect(find.text('Germany: Rank 2'), findsOneWidget);
  });

  testWidgets('ambiguous source identity disables comparisons', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: CountryComparison(
                id: '1',
                category: ChartCategory.freeApps,
                limit: 10,
                identityUnique: false))));
    expect(
        find.textContaining('missing or ambiguous Apple ID'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  test('offline cache is isolated by country, category and limit', () async {
    SharedPreferences.setMockInitialValues({});
    final cache = ChartCache(await SharedPreferences.getInstance());
    await cache.load(
        country: ChartCountry.de,
        category: ChartCategory.songs,
        limit: 25,
        fetch: () async => [entry('1')]);
    for (final key in [
      (ChartCountry.us, ChartCategory.songs, 25),
      (ChartCountry.de, ChartCategory.freeApps, 25),
      (ChartCountry.de, ChartCategory.songs, 10)
    ]) {
      await expectLater(
          cache.load(
              country: key.$1,
              category: key.$2,
              limit: key.$3,
              fetch: () async => throw Exception('offline')),
          throwsException);
    }
  });
}
