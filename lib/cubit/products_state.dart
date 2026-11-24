import '../models/product.dart';

sealed class ProductsState {
  const ProductsState();
}

final class ProductsLoading extends ProductsState {
  const ProductsLoading();
}

final class ProductsError extends ProductsState {
  const ProductsError(this.message);

  final String message;
}

final class ProductsLoaded extends ProductsState {
  const ProductsLoaded(
    this.products, {
    required this.total,
    this.isLoadingMore = false,
    this.loadMoreError,
    this.offlineSince,
    this.offlineReason,
  });

  final List<Product> products;
  final int total;

  /// True while the next page is on its way (the button shows a spinner).
  final bool isLoadingMore;

  /// Set when the last "Load more" failed; the list itself stays on screen.
  final String? loadMoreError;

  /// Stretch 2: when the network failed and this list is the saved copy,
  /// the time it was saved. Null for live data.
  final DateTime? offlineSince;

  /// Stretch 2: why the live request failed (shown in the offline banner).
  final String? offlineReason;

  bool get isOffline => offlineSince != null;

  bool get hasMore => products.length < total;
}
