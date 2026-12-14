import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:top_downloads/src/core/theme/theme_tokens.dart';
import 'package:top_downloads/src/features/charts/data/chart_cache.dart';
import 'package:top_downloads/src/features/charts/domain/chart_category.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/charts/presentation/widgets/country_comparison.dart';
import 'package:top_downloads/src/features/charts/presentation/widgets/rank_history.dart';
import 'package:url_launcher/url_launcher.dart';

class ChartDetailScreen extends StatelessWidget {
  const ChartDetailScreen(
      {required this.entry,
      required this.rank,
      this.limit = 10,
      this.history = const [],
      this.category = ChartCategory.freeApps,
      this.identityUnique = false,
      super.key});

  final ChartEntry entry;
  final int rank;
  final int limit;
  final List<ChartHistoryPoint> history;
  final ChartCategory category;
  final bool identityUnique;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final genres =
        entry.genres.where((genre) => genre.trim().isNotEmpty).join(', ');
    final date = entry.releaseDate;
    return Scaffold(
      appBar: AppBar(title: const Text('Chart details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: SizedBox.square(
                      dimension: 200,
                      child: entry.artworkUrl.trim().isEmpty
                          ? _artworkFallback(context)
                          : CachedNetworkImage(
                              imageUrl: entry.artworkUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) =>
                                  _artworkFallback(context),
                              errorWidget: (context, url, error) =>
                                  _artworkFallback(context),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(entry.name.trim().isEmpty ? 'Unknown title' : entry.name,
                    style: theme.textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.sm),
                Text(
                    entry.artistName.trim().isEmpty
                        ? 'Unknown artist'
                        : entry.artistName,
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.lg),
                Text('Current rank: $rank', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.lg),
                RankHistory(
                    history: history, id: entry.id.trim(), limit: limit),
                const SizedBox(height: AppSpacing.md),
                Text('Genres: ${genres.isEmpty ? 'Not available' : genres}'),
                const SizedBox(height: AppSpacing.sm),
                Text(
                    'Release date: ${date == null ? 'Not available' : '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}'}'),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: entry.url.trim().isEmpty
                      ? null
                      : () => _openStore(context),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open in Apple Store'),
                ),
                if (entry.url.trim().isEmpty)
                  const Text('Store link not available'),
                const SizedBox(height: AppSpacing.lg),
                CountryComparison(
                    id: entry.id,
                    category: category,
                    limit: limit,
                    identityUnique: identityUnique),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _artworkFallback(BuildContext context) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Icon(Icons.image_not_supported_outlined, size: 48),
      );

  Future<void> _openStore(BuildContext context) async {
    try {
      final uri = Uri.tryParse(entry.url.trim());
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty &&
          await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Report invalid or unavailable links below.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The store link could not be opened.')),
      );
    }
  }
}
