import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/data/charts_repository.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/settings/application/country_controller.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

void main() {
  test('country changes trigger a request for the selected country', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final paths = <String>[];
    final repository = ChartsRepository(client: MockClient((request) async {
      paths.add(request.url.path);
      return http.Response('{"feed":{"results":[]}}', 200);
    }));
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(preferences),
      chartsRepositoryProvider.overrideWithValue(repository),
    ]);
    final subscription = container.listen(chartEntriesProvider, (_, __) {});
    await container.read(chartEntriesProvider.future);
    await container
        .read(countryControllerProvider.notifier)
        .select(ChartCountry.ch);
    await container.read(chartEntriesProvider.future);
    expect(paths, [
      '/api/v2/us/apps/top-free/10/apps.json',
      '/api/v2/ch/apps/top-free/10/apps.json',
    ]);
    subscription.close();
    container.dispose();
    repository.close();
  });
}
