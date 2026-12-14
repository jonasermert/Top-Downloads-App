import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_comparison.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';

class ChartResult {
  const ChartResult(this.entries,
      {this.cachedAt, this.comparison, this.history = const []});

  final List<ChartEntry> entries;
  final DateTime? cachedAt;
  final ChartComparison? comparison;
  final List<ChartHistoryPoint> history;

  List<ChartHistoryPoint> historyFor(ChartEntry entry) {
    final id = entry.id.trim();
    if (id.isEmpty || entries.where((e) => e.id.trim() == id).length != 1) {
      return const [];
    }
    return history
        .map((point) => ChartHistoryPoint(
            point.fetchedAt, {if (point.ranks[id] case final rank?) id: rank}))
        .toList();
  }
}

class ChartHistoryPoint {
  const ChartHistoryPoint(this.fetchedAt, this.ranks);
  final DateTime fetchedAt;
  final Map<String, int> ranks;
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
  static const historyLimit = 30;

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

    List<_Snapshot> history(Map<String, dynamic>? data) {
      final values = data?['history'];
      if (values is! List) return [];
      return values.map(snapshot).whereType<_Snapshot>().toList();
    }

    List<ChartHistoryPoint> points(List<_Snapshot> snapshots) =>
        snapshots.map((s) {
          final counts = <String, int>{};
          for (final entry in s.entries.take(limit)) {
            final id = entry.id.trim();
            if (id.isNotEmpty) counts[id] = (counts[id] ?? 0) + 1;
          }
          final ranks = <String, int>{};
          for (var i = 0; i < s.entries.length && i < limit; i++) {
            final id = s.entries[i].id.trim();
            if (id.isNotEmpty && counts[id] == 1) ranks[id] = i + 1;
          }
          return ChartHistoryPoint(s.fetchedAt, ranks);
        }).toList();

    try {
      final entries = await fetch();
      final current = _Snapshot(entries, _clock().toUtc());
      final data = read();
      final previous = snapshot(data);
      final snapshots = history(data);
      if (snapshots.isEmpty && previous != null) snapshots.add(previous);
      snapshots.add(current);
      if (snapshots.length > historyLimit) {
        snapshots.removeRange(0, snapshots.length - historyLimit);
      }
      try {
        await _preferences.setString(
            key,
            jsonEncode({
              ...current.toJson(),
              if (previous != null) 'previous': previous.toJson(),
              'history': snapshots.map((s) => s.toJson()).toList(),
            }));
      } catch (_) {
        // A storage failure must not hide a successful network response.
      }
      return ChartResult(entries,
          comparison: comparison(current, previous),
          history: points(snapshots));
    } catch (error, stackTrace) {
      final data = read();
      final current = snapshot(data);
      if (current != null) {
        return ChartResult(current.entries,
            cachedAt: current.fetchedAt,
            comparison: comparison(current, snapshot(data?['previous'])),
            history: points(history(data)));
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }
}
