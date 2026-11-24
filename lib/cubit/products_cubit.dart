import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/product_api.dart';
import '../data/product_cache.dart';
import 'products_state.dart';

export 'products_state.dart';

class ProductsCubit extends Cubit<ProductsState> {
  // `this._cache` as a named parameter is a private named parameter
  // (Dart 3.12+): callers still write `cache: ...`.
  ProductsCubit(this._api, {this.pageSize = 20, this._cache})
      : super(const ProductsLoading()); // 1.

  final ProductApi _api;
  final int pageSize;

  /// Stretch 2: where the last good first page is kept. Null = no offline copy.
  final ProductCache? _cache;

  /// Stretch 1: the selected category slug, or null for all products.
  String? _category;
  String? get category => _category;

  /// Bumped by every [load]/[refresh], so a "Load more" that was started
  /// before a refresh can not glue an old page onto the new list.
  int _generation = 0;

  /// Guard for T11: true while a "Load more" request is in flight.
  bool _loadingMore = false;

  String get _cacheKey => _category ?? 'all';

  /// First page, with a full-screen spinner. Also used by the Retry button.
  Future<void> load() async {
    final generation = ++_generation;
    _loadingMore = false;
    emit(const ProductsLoading());
    await _loadFirstPage(generation);
  }

  /// Pull-to-refresh: reloads the first page but keeps the current list on
  /// screen (the RefreshIndicator already shows progress).
  Future<void> refresh() async {
    final generation = ++_generation;
    _loadingMore = false;
    await _loadFirstPage(generation);
  }

  /// Stretch 1: switch to one category (or back to all with null) and load
  /// its first page from `/products/category/{slug}`.
  Future<void> showCategory(String? slug) async {
    if (slug == _category && state is! ProductsError) return;
    _category = slug;
    await load();
  }

  Future<void> _loadFirstPage(int generation) async {
    try {
      final page = await _api.getProducts(limit: pageSize, category: _category);
      if (isClosed || generation != _generation) return; // 2.
      emit(ProductsLoaded(page.products, total: page.total));
      await _cache?.save(_cacheKey, page);
    } on ApiException catch (e) {
      // Stretch 2: no network? Show the saved copy, marked as offline.
      final saved = await _cache?.read(_cacheKey);
      if (isClosed || generation != _generation) return;
      if (saved != null) {
        emit(ProductsLoaded(
          saved.page.products,
          // Nothing more can be paged in offline, so hide "Load more".
          total: saved.page.products.length,
          offlineSince: saved.savedAt,
          offlineReason: e.message,
        ));
      } else {
        emit(ProductsError(e.message)); // 3.
      }
    }
  }

  /// T11: the next page starts at `skip: products.length`. A second call
  /// while one is running returns at once without a second request.
  Future<void> loadMore() async {
    final current = state;
    if (current is! ProductsLoaded || !current.hasMore || _loadingMore) return;

    _loadingMore = true;
    final generation = _generation;
    emit(ProductsLoaded(current.products, total: current.total, isLoadingMore: true));
    try {
      final page = await _api.getProducts(
        limit: pageSize,
        skip: current.products.length,
        category: _category,
      );
      if (isClosed || generation != _generation) return;
      emit(ProductsLoaded(
        [...current.products, ...page.products],
        total: page.total,
      ));
    } on ApiException catch (e) {
      if (isClosed || generation != _generation) return;
      emit(ProductsLoaded(current.products, total: current.total, loadMoreError: e.message));
    } finally {
      if (generation == _generation) _loadingMore = false;
    }
  }
}
