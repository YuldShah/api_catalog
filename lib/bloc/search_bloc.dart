import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/product_api.dart';
import 'search_event.dart';
import 'search_state.dart';

export 'search_event.dart';
export 'search_state.dart';

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  /// [submitTransformer] is only overridden by the T15 test, which compares
  /// `restartable()` with Bloc's default (concurrent) transformer. The app
  /// always uses the default value, `restartable()`.
  SearchBloc(this._api, {EventTransformer<SearchSubmitted>? submitTransformer})
      : super(const SearchIdle()) {
    on<SearchSubmitted>(_onSubmitted, transformer: submitTransformer ?? restartable()); // 1.
    on<SearchCleared>((event, emit) => emit(const SearchIdle()));
  }

  final ProductApi _api;

  Future<void> _onSubmitted(SearchSubmitted event, Emitter<SearchState> emit) async {
    final query = event.query.trim();
    if (query.isEmpty) {
      emit(const SearchIdle());
      return;
    }
    emit(const SearchLoading());
    try {
      final page = await _api.search(query);
      emit(page.products.isEmpty ? SearchEmpty(query) : SearchResults(page.products)); // 2.
    } on ApiException catch (e) {
      emit(SearchError(e.message));
    }
  }
}
