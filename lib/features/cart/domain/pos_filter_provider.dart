import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/l10n/pos_locale.dart';

const _gridKey = 'pos_grid_view';

enum PosSortMode { mostSold, nameAZ, nameZA, priceLH, priceHL }

class PosFilterState {
  const PosFilterState({
    this.sortMode = PosSortMode.mostSold,
    this.selectedCategoryId,
    this.isGrid = true,
    this.search = '',
    this.favoritesOnly = false,
  });

  final PosSortMode sortMode;
  final int? selectedCategoryId;
  final bool isGrid;
  final String search;
  final bool favoritesOnly;

  PosFilterState copyWith({
    PosSortMode? sortMode,
    int? selectedCategoryId,
    bool clearCategory = false,
    bool? isGrid,
    String? search,
    bool? favoritesOnly,
  }) =>
      PosFilterState(
        sortMode: sortMode ?? this.sortMode,
        selectedCategoryId: clearCategory
            ? null
            : (selectedCategoryId ?? this.selectedCategoryId),
        isGrid: isGrid ?? this.isGrid,
        search: search ?? this.search,
        favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      );
}

class PosFilterNotifier extends StateNotifier<PosFilterState> {
  PosFilterNotifier([this._box])
      : super(PosFilterState(isGrid: _box?.get(_gridKey) != false));

  final Box<dynamic>? _box;

  void setSortMode(PosSortMode m) => state = state.copyWith(sortMode: m);
  void setCategory(int? id) => id == null
      ? state = state.copyWith(clearCategory: true)
      : state = state.copyWith(selectedCategoryId: id);
  Future<void> toggleView() async {
    state = state.copyWith(isGrid: !state.isGrid);
    await _box?.put(_gridKey, state.isGrid);
  }

  void setSearch(String q) => state = state.copyWith(search: q);
  void clearSearch() => state = state.copyWith(search: '');

  /// Search, category and favourites-only all off; sort and view stay.
  void clearFilters() => state =
      state.copyWith(search: '', clearCategory: true, favoritesOnly: false);
  void toggleFavoritesOnly() =>
      state = state.copyWith(favoritesOnly: !state.favoritesOnly);
}

final posFilterProvider =
    StateNotifierProvider<PosFilterNotifier, PosFilterState>(
  (ref) =>
      PosFilterNotifier(indonesiaOnly ? ref.watch(settingsBoxProvider) : null),
);
