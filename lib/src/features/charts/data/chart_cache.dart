import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_comparison.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';

class ChartResult {
  const ChartResult(this.entries, {this.cachedAt, this.comparison});

  final List<ChartEntry> entries;
  final DateTime? cachedAt;
  final ChartComparison? comparison;
}

class _Snapshot {
  const _Snapshot(this.entries, this.fetchedAt);

  final List<ChartEntry> entries;
  final DateTime fetchedAt;

  factory _Snapshot.fromJson(Map<String, dynamic> data) {
    final fetchedAt = DateTime.parse(data['cachedAt'] as String).toUtc();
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
              DateTime.tryParse(entry['releaseDate'] as String) == null)) {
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
    return _Snapshot(entries, fetchedAt);
  }

  Map<String, dynamic> toJson() => {
        'cachedAt': fetchedAt.toUtc().toIso8601String(),
        'entries': entries
            .map((entry) => {
                  'id': entry.id,
                  'name': entry.name,
                  'artistName': entry.artistName,
                  'artworkUrl100': entry.artworkUrl,
                  'url': entry.url,
                  'releaseDate': entry.releaseDate?.toIso8601String(),
                  'genres': entry.genres.map((name) => {'name': name}).toList(),
                })
            .toList(),
      };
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
    Map<String, dynamic>? read() {
      try {
        final raw = _preferences.getString(key);
        return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        return null;
      }
    }

    _Snapshot? snapshot(Object? data) {
      try {
        return data == null
            ? null
            : _Snapshot.fromJson(data as Map<String, dynamic>);
      } catch (_) {
        return null;
      }
    }

    ChartComparison? comparison(_Snapshot current, _Snapshot? previous) =>
        previous == null
            ? null
            : ChartComparison(
                previousEntries: previous.entries,
                previousFetchedAt: previous.fetchedAt,
                fetchedAt: current.fetchedAt,
              );

    try {
      final entries = await fetch();
      final current = _Snapshot(entries, _clock().toUtc());
      final previous = snapshot(read());
      try {
        await _preferences.setString(
            key,
            jsonEncode({
              ...current.toJson(),
              if (previous != null) 'previous': previous.toJson(),
            }));
      } catch (_) {
        // A storage failure must not hide a successful network response.
      }
      return ChartResult(entries, comparison: comparison(current, previous));
    } catch (error, stackTrace) {
      final data = read();
      final current = snapshot(data);
      if (current != null) {
        return ChartResult(current.entries,
            cachedAt: current.fetchedAt,
            comparison: comparison(current, snapshot(data?['previous'])));
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
