import '../models/product.dart';

sealed class SearchState {
  const SearchState();
}

/// Nothing searched yet, or the field was cleared.
final class SearchIdle extends SearchState {
  const SearchIdle();
}

/// A request is on its way.
final class SearchLoading extends SearchState {
  const SearchLoading();
}

/// At least one product matched.
final class SearchResults extends SearchState {
  const SearchResults(this.products);

  final List<Product> products;
}

/// The server answered fine, but nothing matched. Not an error.
final class SearchEmpty extends SearchState {
  const SearchEmpty(this.query);

  final String query;
}

/// The request failed (no network, timeout, bad status, …).
final class SearchError extends SearchState {
  const SearchError(this.message);

  final String message;
}
