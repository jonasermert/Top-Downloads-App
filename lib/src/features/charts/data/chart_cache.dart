import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';

class ChartResult {
  const ChartResult(this.entries, {this.cachedAt});

  final List<ChartEntry> entries;
  final DateTime? cachedAt;
}

class ChartCache {
  ChartCache(this._preferences, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final SharedPreferences _preferences;
  final DateTime Function() _clock;

  String _key(ChartCountry country, ChartCategory category, int limit) =>
      'chart_cache_v1_${country.name}_${category.name}_$limit';

  Future<ChartResult> load({
    required ChartCountry country,
    required ChartCategory category,
    required int limit,
    required Future<List<ChartEntry>> Function() fetch,
  }) async {
    final key = _key(country, category, limit);
    try {
      final entries = await fetch();
      final cachedAt = _clock().toUtc();
      try {
        await _preferences.setString(
            key,
            jsonEncode({
              'cachedAt': cachedAt.toIso8601String(),
              'entries': entries
                  .map((entry) => {
                        'id': entry.id,
                        'name': entry.name,
                        'artistName': entry.artistName,
                        'artworkUrl100': entry.artworkUrl,
                        'url': entry.url,
                        'releaseDate': entry.releaseDate?.toIso8601String(),
                        'genres':
                            entry.genres.map((name) => {'name': name}).toList(),
                      })
                  .toList(),
            }));
      } catch (_) {
        // A storage failure must not hide a successful network response.
      }
      return ChartResult(entries);
    } catch (error, stackTrace) {
      try {
        final raw = _preferences.getString(key);
        if (raw != null) {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          final cachedAt = DateTime.parse(data['cachedAt'] as String);
          final entries = (data['entries'] as List<dynamic>).map((value) {
            final entry = value as Map<String, dynamic>;
            for (final field in [
              'id',
              'name',
              'artistName',
              'artworkUrl100',
              'url'
            ]) {
              if (entry[field] is! String) throw const FormatException();
            }
            if (entry['releaseDate'] != null &&
                (entry['releaseDate'] is! String ||
                    DateTime.tryParse(entry['releaseDate'] as String) ==
                        null)) {
              throw const FormatException();
            }
            final genres = entry['genres'] as List<dynamic>;
            for (final genre in genres) {
              if (genre is! Map<String, dynamic> || genre['name'] is! String) {
                throw const FormatException();
              }
            }
            return ChartEntry.fromJson(entry);
          }).toList(growable: false);
          return ChartResult(entries, cachedAt: cachedAt);
        }
      } catch (_) {
        // Treat unreadable or corrupt cache entries as missing.
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
