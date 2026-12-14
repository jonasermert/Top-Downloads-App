import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

final countryControllerProvider =
    NotifierProvider<CountryController, ChartCountry>(CountryController.new);

class CountryController extends Notifier<ChartCountry> {
  static const _key = 'chart_country';

  @override
  ChartCountry build() {
    final value = ref.read(sharedPreferencesProvider).getString(_key);
    return ChartCountry.values
            .where((country) => country.name == value)
            .firstOrNull ??
        ChartCountry.us;
  }

  Future<void> select(ChartCountry country) async {
    state = country;
    await ref.read(sharedPreferencesProvider).setString(_key, country.name);
  }
}
