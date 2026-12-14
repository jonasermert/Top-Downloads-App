import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:top_downloads/src/core/theme/theme_tokens.dart';
import 'package:top_downloads/src/features/charts/application/charts_controller.dart';
import 'package:top_downloads/src/features/charts/data/chart_cache.dart';
import 'package:top_downloads/src/features/charts/domain/chart_comparison.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/charts/presentation/chart_detail_screen.dart';
import 'package:top_downloads/src/features/favorites/application/favorites_controller.dart';

class ChartCard extends ConsumerWidget {
  const ChartCard(
      {required this.entry,
      required this.rank,
      this.change,
      this.limit,
      this.history = const [],
      this.identityUnique = false,
      super.key});

  final ChartEntry entry;
  final int rank;
  final RankChange? change;
  final int? limit;
  final List<ChartHistoryPoint> history;
  final bool identityUnique;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final category = ref.watch(chartCategoryProvider);
    final itemType = category.itemType;
    final isFavorite = ref.watch(favoritesControllerProvider).any(
          (favorite) => favorite.matches(itemType, entry.id),
        );
    final medalColor = switch (rank) {
      1 => const Color(0xFFFFC857),
      2 => const Color(0xFFB9C2CC),
      3 => const Color(0xFFCD8B62),
      _ => scheme.surfaceContainerHighest,
    };

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ChartDetailScreen(
              entry: entry,
              rank: rank,
              limit: limit ?? 10,
              history: history,
              category: category,
              identityUnique: identityUnique),
        )),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              SizedBox(
                width: 38,
                child: Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: medalColor,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        color: rank <= 3
                            ? const Color(0xFF241B08)
                            : scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: _Artwork(
                  imageUrl: entry.artworkUrl,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      entry.artistName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    if (change case final change?) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        switch (change.kind) {
                          RankChangeKind.up => '↑ ${change.positions}',
                          RankChangeKind.down => '↓ ${change.positions}',
                          RankChangeKind.unchanged => 'Unchanged',
                          RankChangeKind.newEntry => 'New in Top $limit',
                        },
                        style: Theme.of(context).textTheme.labelMedium,
                        semanticsLabel: switch (change.kind) {
                          RankChangeKind.up =>
                            'Up ${change.positions} positions',
                          RankChangeKind.down =>
                            'Down ${change.positions} positions',
                          RankChangeKind.unchanged => 'Rank unchanged',
                          RankChangeKind.newEntry => 'New in Top $limit',
                        },
                      ),
                    ],
                    if (entry.genres.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        entry.genres.first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton(
                tooltip: entry.id.trim().isEmpty
                    ? 'Favorite unavailable without Apple ID'
                    : isFavorite
                        ? 'Remove from favorites'
                        : 'Add to favorites',
                icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
                color: scheme.primary,
                onPressed: entry.id.trim().isEmpty
                    ? null
                    : () async {
                        try {
                          await ref
                              .read(favoritesControllerProvider.notifier)
                              .toggle(itemType, entry);
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text('Favorites could not be saved.'),
                            ));
                          }
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.imageUrl, required this.backgroundColor});

  final String imageUrl;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return ColoredBox(
        color: backgroundColor,
        child: const SizedBox.square(
          dimension: 76,
          child: Icon(Icons.apps_rounded),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: 76,
      height: 76,
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (context, url) => ColoredBox(
        color: backgroundColor,
        child: const Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      errorWidget: (context, url, error) => ColoredBox(
        color: backgroundColor,
        child: const Icon(Icons.image_not_supported_outlined),
      ),
    );
  }
}
