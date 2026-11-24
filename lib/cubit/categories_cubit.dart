import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/product_api.dart';
import 'categories_state.dart';

export 'categories_state.dart';

/// Stretch 1: loads `/products/category-list` for the chip row and remembers
/// which chip is selected. The products of that category are loaded by
/// [ProductsCubit.showCategory], so paging, refresh and retry keep working.
class CategoriesCubit extends Cubit<CategoriesState> {
  CategoriesCubit(this._api) : super(const CategoriesLoading());

  final ProductApi _api;

  Future<void> load() async {
    emit(const CategoriesLoading());
    try {
      final categories = await _api.getCategories();
      if (isClosed) return;
      emit(CategoriesLoaded(categories));
    } on ApiException catch (e) {
      if (!isClosed) emit(CategoriesError(e.message));
    }
  }

  /// [slug] null means "All".
  void select(String? slug) {
    final current = state;
    if (current is CategoriesLoaded && current.selected != slug) {
      emit(CategoriesLoaded(current.categories, selected: slug));
    }
  }
}
