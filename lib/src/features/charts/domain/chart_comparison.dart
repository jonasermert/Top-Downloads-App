import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';

enum RankChangeKind { up, down, unchanged, newEntry }

class RankChange {
  const RankChange(this.kind, {this.positions = 0});

  final RankChangeKind kind;
  final int positions;
}

class ChartComparison {
  ChartComparison({
    required this.previousEntries,
    required this.previousFetchedAt,
    required this.fetchedAt,
  });

  final List<ChartEntry> previousEntries;
  final DateTime previousFetchedAt;
  final DateTime fetchedAt;

  List<RankChange?> changesFor(List<ChartEntry> entries) {
    Map<String, int> counts(List<ChartEntry> items) {
      final result = <String, int>{};
      for (final entry in items) {
        final id = entry.id.trim();
        if (id.isNotEmpty) result[id] = (result[id] ?? 0) + 1;
      }
      return result;
    }

    final previousCounts = counts(previousEntries);
    final currentCounts = counts(entries);
    final previousRanks = <String, int>{};
    for (var i = 0; i < previousEntries.length; i++) {
      final id = previousEntries[i].id.trim();
      if (id.isNotEmpty && previousCounts[id] == 1) previousRanks[id] = i + 1;
    }
    final previousComplete = previousEntries.every((entry) =>
        entry.id.trim().isNotEmpty && previousCounts[entry.id.trim()] == 1);
    return List.generate(entries.length, (index) {
      final id = entries[index].id.trim();
      if (id.isEmpty ||
          currentCounts[id] != 1 ||
          (previousCounts[id] ?? 0) > 1) {
        return null;
      }
      final previousRank = previousRanks[id];
      if (previousRank == null) {
        return previousComplete
            ? const RankChange(RankChangeKind.newEntry)
            : null;
      }
      final difference = previousRank - (index + 1);
      if (difference > 0) {
        return RankChange(RankChangeKind.up, positions: difference);
      }
      if (difference < 0) {
        return RankChange(RankChangeKind.down, positions: -difference);
      }
      return const RankChange(RankChangeKind.unchanged);
    }, growable: false);
  }
}
