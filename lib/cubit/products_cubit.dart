import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/product_api.dart';
import 'products_state.dart';

export 'products_state.dart';

class ProductsCubit extends Cubit<ProductsState> {
  ProductsCubit(this._api, {this.pageSize = 20}) : super(const ProductsLoading()); // 1.

  final ProductApi _api;
  final int pageSize;

  /// Bumped by every [load]/[refresh], so a "Load more" that was started
  /// before a refresh can not glue an old page onto the new list.
  int _generation = 0;

  /// Guard for T11: true while a "Load more" request is in flight.
  bool _loadingMore = false;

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

  Future<void> _loadFirstPage(int generation) async {
    try {
      final page = await _api.getProducts(limit: pageSize);
      if (isClosed || generation != _generation) return; // 2.
      emit(ProductsLoaded(page.products, total: page.total));
    } on ApiException catch (e) {
      if (!isClosed && generation == _generation) emit(ProductsError(e.message)); // 3.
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
      final page = await _api.getProducts(limit: pageSize, skip: current.products.length);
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
