import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_country.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';

enum CountryRankKind { found, absent, unknown }

({CountryRankKind kind, int? rank}) countryRank(
    List<ChartEntry> entries, String id, int limit) {
  id = id.trim();
  if (id.isEmpty) return (kind: CountryRankKind.unknown, rank: null);
  final visible = entries.take(limit).toList();
  final matches = <int>[];
  for (var i = 0; i < visible.length; i++) {
    if (visible[i].id.trim() == id) matches.add(i + 1);
  }
  if (matches.length == 1) {
    return (kind: CountryRankKind.found, rank: matches.single);
  }
  if (matches.isNotEmpty || visible.any((entry) => entry.id.trim().isEmpty)) {
    return (kind: CountryRankKind.unknown, rank: null);
  }
  final ids = visible.map((entry) => entry.id.trim()).toSet();
  if (ids.length != visible.length) {
    return (kind: CountryRankKind.unknown, rank: null);
  }
  return (kind: CountryRankKind.absent, rank: null);
}

class CountryComparison extends StatefulWidget {
  const CountryComparison(
      {required this.id,
      required this.category,
      required this.limit,
      required this.identityUnique,
      super.key});

  final String id;
  final ChartCategory category;
  final int limit;
  final bool identityUnique;

  @override
  State<CountryComparison> createState() => _CountryComparisonState();
}

class _CountryComparisonState extends State<CountryComparison> {
  final selected = <ChartCountry>{};

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Country comparison',
              style: Theme.of(context).textTheme.titleMedium),
          Text('${widget.category.label} · Top ${widget.limit}'),
          if (!widget.identityUnique || widget.id.trim().isEmpty)
            const Text(
                'Comparison unavailable: missing or ambiguous Apple ID in the original chart.')
          else
            for (final country in ChartCountry.values) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(country.label),
                value: selected.contains(country),
                onChanged: (value) => setState(() {
                  if (value == true) {
                    selected.add(country);
                  } else {
                    selected.remove(country);
                  }
                }),
              ),
              if (selected.contains(country))
                _CountryResult(
                    country: country,
                    category: widget.category,
                    limit: widget.limit,
                    id: widget.id),
            ],
        ],
      );
}

class _CountryResult extends ConsumerWidget {
  const _CountryResult(
      {required this.country,
      required this.category,
      required this.limit,
      required this.id});
  final ChartCountry country;
  final ChartCategory category;
  final int limit;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (country, category, limit);
    final result = ref.watch(countryChartProvider(key));
    return result.when(
      loading: () => Text('${country.label}: Loading…'),
      error: (error, stack) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${country.label}: Error: $error'),
          TextButton(
              onPressed: () => ref.invalidate(countryChartProvider(key)),
              child: const Text('Retry')),
        ],
      ),
      data: (chart) {
        final rank = countryRank(chart.entries, id, limit);
        final status = switch (rank.kind) {
          CountryRankKind.found => 'Rank ${rank.rank}',
          CountryRankKind.absent => 'Not in loaded Top $limit',
          CountryRankKind.unknown => 'Unknown: missing or duplicate Apple IDs',
        };
        final cachedAt = chart.cachedAt;
        return Text(
            '${country.label}: $status${cachedAt == null ? '' : '\nOffline: cached ${cachedAt.toLocal().toString().substring(0, 19)} (local time)'}');
      },
    );
  }
}
