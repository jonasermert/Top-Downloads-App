import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:top_downloads/src/features/charts/data/chart_cache.dart';
import 'package:top_downloads/src/features/charts/data/charts_repository.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/settings/application/country_controller.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

final chartsRepositoryProvider = Provider<ChartsRepository>((ref) {
  final repository = ChartsRepository();
  ref.onDispose(repository.close);
  return repository;
});

final chartCategoryProvider = StateProvider<ChartCategory>(
  (ref) => ChartCategory.freeApps,
);

final chartLimitProvider = StateProvider<int>((ref) => 10);

final chartSearchProvider = StateProvider.autoDispose<String>((ref) {
  ref.watch(chartCategoryProvider);
  ref.watch(chartLimitProvider);
  ref.watch(countryControllerProvider);
  return '';
});

final chartGenreProvider = StateProvider.autoDispose<String?>((ref) {
  ref.watch(chartCategoryProvider);
  ref.watch(chartLimitProvider);
  ref.watch(countryControllerProvider);
  return null;
});

final chartEntriesProvider =
    FutureProvider.autoDispose<List<ChartEntry>>((ref) {
  final category = ref.watch(chartCategoryProvider);
  final limit = ref.watch(chartLimitProvider);
  final country = ref.watch(countryControllerProvider);
  return ref.watch(chartsRepositoryProvider).fetchChart(
        category: category,
        limit: limit,
        country: country,
      );
}, retry: (retryCount, error) => null);

final chartResultProvider = FutureProvider.autoDispose<ChartResult>((ref) {
  final category = ref.watch(chartCategoryProvider);
  final limit = ref.watch(chartLimitProvider);
  final country = ref.watch(countryControllerProvider);
  final future = ref.watch(chartEntriesProvider.future);
  return ChartCache(ref.watch(sharedPreferencesProvider)).load(
    country: country,
    category: category,
    limit: limit,
    fetch: () => future,
  );
}, retry: (retryCount, error) => null);

final countryChartProvider = FutureProvider.autoDispose
    .family<ChartResult, (ChartCountry, ChartCategory, int)>((ref, key) {
  final (country, category, limit) = key;
  final repository = ref.watch(chartsRepositoryProvider);
  return ChartCache(ref.watch(sharedPreferencesProvider)).load(
    country: country,
    category: category,
    limit: limit,
    fetch: () => repository.fetchChart(
        category: category, limit: limit, country: country),
  );
}, retry: (retryCount, error) => null);
