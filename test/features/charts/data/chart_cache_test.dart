import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/features/charts/data/chart_cache.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_comparison.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';

const entry = ChartEntry(
  id: '1',
  name: 'First',
  artistName: 'Artist',
  artworkUrl: 'image',
  url: 'store',
  releaseDate: null,
  genres: ['Music'],
);
const updated = ChartEntry(
  id: '2',
  name: 'Updated',
  artistName: 'Artist',
  artworkUrl: '',
  url: '',
  releaseDate: null,
  genres: [],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences preferences;
  late ChartCache cache;
  var now = DateTime.utc(2026, 1, 1);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    now = DateTime.utc(2026, 1, 1);
    cache = ChartCache(preferences, clock: () => now);
  });

  Future<ChartResult> load({
    ChartCountry country = ChartCountry.us,
    ChartCategory category = ChartCategory.freeApps,
    int limit = 10,
    required Future<List<ChartEntry>> Function() fetch,
  }) =>
      cache.load(
          country: country, category: category, limit: limit, fetch: fetch);

  Future<List<ChartEntry>> fail() async => throw Exception('network failure');

  test('history persists, is bounded and offline loads do not append',
      () async {
    for (var i = 0; i < 35; i++) {
      now = DateTime.utc(2026, 1, 1).add(Duration(days: i));
      await load(
          fetch: () async => i.isEven ? [entry, updated] : [updated, entry]);
    }
    cache = ChartCache(preferences, clock: () => now);
    final first = await load(fetch: fail);
    final second = await load(fetch: fail);
    expect(first.history.length, ChartCache.historyLimit);
    expect(second.history.length, ChartCache.historyLimit);
    expect(first.history.first.fetchedAt, DateTime.utc(2026, 1, 6));
    expect(first.historyFor(entry).first.ranks['1'], 2);
    expect(first.historyFor(entry).last.ranks['1'], 1);
  });

  test('history isolates chart keys and marks ambiguous or absent IDs unknown',
      () async {
    const missing = ChartEntry(
        id: '',
        name: '',
        artistName: '',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: []);
    await load(fetch: () async => [entry, updated]);
    await load(fetch: () async => [updated, entry, entry, missing]);
    final result = await load(fetch: () async => [updated, entry]);
    expect(result.historyFor(entry).map((p) => p.ranks['1']), [1, null, 2]);
    expect(result.historyFor(missing), isEmpty);
    final duplicate = await load(fetch: () async => [entry, entry]);
    expect(duplicate.historyFor(entry), isEmpty);
    for (final other in [
      await load(country: ChartCountry.de, fetch: () async => [entry]),
      await load(category: ChartCategory.songs, fetch: () async => [entry]),
      await load(limit: 25, fetch: () async => [entry]),
    ]) {
      expect(other.history.length, 1);
    }
  });

  test('falls back to persisted entries and their fetch time', () async {
    final live = await load(fetch: () async => [entry]);
    expect(live.cachedAt, isNull);
    cache = ChartCache(preferences);
    final offline = await load(fetch: fail);
    expect(offline.cachedAt, DateTime.utc(2026, 1, 1));
    expect(offline.entries.single.name, 'First');
    expect(offline.entries.single.genres, ['Music']);
  });

  test('separates country, category and limit and preserves missing errors',
      () async {
    await load(fetch: () async => [entry]);
    for (final future in [
      load(country: ChartCountry.de, fetch: fail),
      load(category: ChartCategory.songs, fetch: fail),
      load(limit: 25, fetch: fail),
    ]) {
      await expectLater(future, throwsA(isA<Exception>()));
    }
    expect((await load(fetch: fail)).entries.single.id, '1');
  });

  test('successful refresh replaces data and timestamp', () async {
    await load(fetch: () async => [entry]);
    now = DateTime.utc(2026, 2, 1);
    await load(fetch: () async => [updated]);
    final offline = await load(fetch: fail);
    expect(offline.entries.single.name, 'Updated');
    expect(offline.cachedAt, now);
  });

  test('corrupt cache preserves the original fetch error', () async {
    for (final value in [
      'invalid json',
      '{"cachedAt":"bad","entries":[]}',
      '{"cachedAt":"2026-01-01T00:00:00Z","entries":[{}]}'
    ]) {
      await preferences.setString('chart_cache_v1_us_freeApps_10', value);
      await expectLater(
          load(fetch: fail),
          throwsA(predicate(
            (error) => error.toString().contains('network failure'),
          )));
    }
  });

  test('compares successful refreshes and preserves comparison offline',
      () async {
    final first = await load(fetch: () async => [entry, updated]);
    expect(first.comparison, isNull);
    now = DateTime.utc(2026, 2, 1);
    final second = await load(fetch: () async => [updated, entry]);
    expect(second.comparison!.previousFetchedAt, DateTime.utc(2026, 1, 1));
    expect(second.comparison!.fetchedAt, now);
    expect(second.comparison!.changesFor(second.entries).map((c) => c?.kind),
        [RankChangeKind.up, RankChangeKind.down]);
    cache = ChartCache(preferences, clock: () => now);
    final offline = await load(fetch: fail);
    expect(offline.comparison!.previousFetchedAt, DateTime.utc(2026, 1, 1));
    expect(offline.comparison!.changesFor(offline.entries).map((c) => c?.kind),
        [RankChangeKind.up, RankChangeKind.down]);
    now = DateTime.utc(2026, 3, 1);
    final third = await load(fetch: () async => [updated, entry]);
    expect(third.comparison!.previousFetchedAt, DateTime.utc(2026, 2, 1));
    expect(third.comparison!.changesFor(third.entries).map((c) => c?.kind),
        [RankChangeKind.unchanged, RankChangeKind.unchanged]);
  });

  test('comparison is isolated by country, category and limit', () async {
    await load(fetch: () async => [entry]);
    for (final result in [
      await load(country: ChartCountry.de, fetch: () async => [updated]),
      await load(category: ChartCategory.songs, fetch: () async => [updated]),
      await load(limit: 25, fetch: () async => [updated]),
    ]) {
      expect(result.comparison, isNull);
    }
    final result = await load(fetch: () async => [updated]);
    expect(result.comparison!.changesFor(result.entries).single!.kind,
        RankChangeKind.newEntry);
  });

  test('missing and duplicate IDs never produce misleading changes', () async {
    const missing = ChartEntry(
        id: '',
        name: '',
        artistName: '',
        artworkUrl: '',
        url: '',
        releaseDate: null,
        genres: []);
    await load(fetch: () async => [entry, missing, updated, updated]);
    final result =
        await load(fetch: () async => [entry, missing, updated, updated]);
    final changes = result.comparison!.changesFor(result.entries);
    expect(changes[0]!.kind, RankChangeKind.unchanged);
    expect(changes.skip(1), everyElement(isNull));
    final next = await load(
        fetch: () async => [
              const ChartEntry(
                  id: '3',
                  name: '',
                  artistName: '',
                  artworkUrl: '',
                  url: '',
                  releaseDate: null,
                  genres: [])
            ]);
    expect(next.comparison!.changesFor(next.entries).single, isNull);
  });

  test('corrupt previous comparison leaves usable current cache intact',
      () async {
    await load(fetch: () async => [entry]);
    final raw = preferences.getString('chart_cache_v1_us_freeApps_10')!;
    await preferences.setString('chart_cache_v1_us_freeApps_10',
        raw.replaceFirst('"entries":', '"previous":{},"entries":'));
    final offline = await load(fetch: fail);
    expect(offline.entries.single.id, '1');
    expect(offline.comparison, isNull);
  });
}
