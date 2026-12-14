import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/settings/application/country_controller.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

void main() {
  group('CountryController', () {
    test('should persist the selection and restore it in a new container',
        () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
      ]);
      expect(container.read(countryControllerProvider), ChartCountry.us);
      await container
          .read(countryControllerProvider.notifier)
          .select(ChartCountry.de);
      expect(container.read(countryControllerProvider), ChartCountry.de);
      container.dispose();

      final restored = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
      ]);
      expect(restored.read(countryControllerProvider), ChartCountry.de);
      restored.dispose();
    });

    test('should fall back to US for an unknown stored country', () async {
      SharedPreferences.setMockInitialValues({'chart_country': 'unknown'});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
      ]);
      expect(container.read(countryControllerProvider), ChartCountry.us);
      container.dispose();
    });
  });
}
