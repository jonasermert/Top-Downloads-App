import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:top_downloads/src/features/charts/domain/chart_entry.dart';
import 'package:top_downloads/src/features/settings/application/theme_controller.dart';

class Favorite {
  const Favorite({required this.itemType, required this.entry});

  final String itemType;
  final ChartEntry entry;

  bool matches(String type, String id) => itemType == type && entry.id == id;

  Map<String, dynamic> toJson() => {
        'itemType': itemType,
        'id': entry.id,
        'name': entry.name,
        'artistName': entry.artistName,
        'artworkUrl100': entry.artworkUrl,
        'url': entry.url,
        'releaseDate': entry.releaseDate?.toIso8601String(),
        'genres': entry.genres.map((name) => {'name': name}).toList(),
      };
}

final favoritesControllerProvider =
    NotifierProvider<FavoritesController, List<Favorite>>(
        FavoritesController.new);

class FavoritesController extends Notifier<List<Favorite>> {
  static const _key = 'favorites';
  Future<void> _pendingWrite = Future.value();

  @override
  List<Favorite> build() {
    final stored = ref.read(sharedPreferencesProvider).getString(_key);
    if (stored == null) return [];
    try {
      final decoded = jsonDecode(stored) as List<dynamic>;
      final favorites = <Favorite>[];
      for (final item in decoded) {
        try {
          final json = Map<String, dynamic>.from(item as Map);
          final type = json['itemType'] as String;
          final entry = ChartEntry.fromJson(json);
          if ((type == 'apps' || type == 'songs') &&
              entry.id.trim().isNotEmpty &&
              !favorites.any((favorite) => favorite.matches(type, entry.id))) {
            favorites.add(Favorite(itemType: type, entry: entry));
          }
        } catch (_) {
          continue;
        }
      }
      return favorites;
    } catch (_) {
      return [];
    }
  }

  Future<void> toggle(String itemType, ChartEntry entry) {
    if (entry.id.trim().isEmpty ||
        (itemType != 'apps' && itemType != 'songs')) {
      return Future.value();
    }
    final exists =
        state.any((favorite) => favorite.matches(itemType, entry.id));
    state = exists
        ? state
            .where((favorite) => !favorite.matches(itemType, entry.id))
            .toList()
        : [...state, Favorite(itemType: itemType, entry: entry)];
    final value =
        jsonEncode(state.map((favorite) => favorite.toJson()).toList());
    final preferences = ref.read(sharedPreferencesProvider);
    final write = _pendingWrite.then((_) async {
      if (!await preferences.setString(_key, value)) {
        throw StateError('Could not save favorites');
      }
    });
    _pendingWrite = write.catchError((Object _) {});
    return write;
  }
}
