import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:top_downloads/src/features/favorites/application/favorites_controller.dart';
import 'package:url_launcher/url_launcher.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: favorites.isEmpty
          ? const Center(child: Text('No favorites yet.'))
          : ListView.builder(
              itemCount: favorites.length,
              itemBuilder: (context, index) {
                final favorite = favorites[index];
                final entry = favorite.entry;
                return ListTile(
                  title: Text(entry.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.artistName),
                      if (entry.url.isNotEmpty)
                        Text('Open in Apple Store',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.primary)),
                    ],
                  ),
                  leading: Icon(favorite.itemType == 'apps'
                      ? Icons.apps_rounded
                      : Icons.music_note_rounded),
                  trailing: IconButton(
                    tooltip: 'Remove from favorites',
                    icon: const Icon(Icons.favorite),
                    onPressed: () async {
                      try {
                        await ref
                            .read(favoritesControllerProvider.notifier)
                            .toggle(favorite.itemType, entry);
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
                  onTap: entry.url.isEmpty
                      ? null
                      : () async {
                          try {
                            if (await launchUrl(Uri.parse(entry.url),
                                mode: LaunchMode.externalApplication)) {
                              return;
                            }
                          } catch (_) {
                            // Report invalid or unavailable links below.
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content:
                                  Text('The store link could not be opened.'),
                            ));
                          }
                        },
                );
              },
            ),
    );
  }
}
