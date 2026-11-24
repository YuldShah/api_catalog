sealed class CategoriesState {
  const CategoriesState();
}

final class CategoriesLoading extends CategoriesState {
  const CategoriesLoading();
}

final class CategoriesError extends CategoriesState {
  const CategoriesError(this.message);

  final String message;
}

final class CategoriesLoaded extends CategoriesState {
  const CategoriesLoaded(this.categories, {this.selected});

  /// Slugs such as `beauty` or `home-decoration`.
  final List<String> categories;

  /// The chosen slug, or null for "All".
  final String? selected;
}
