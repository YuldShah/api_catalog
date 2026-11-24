import 'dart:io';

import 'package:api_catalog/bloc/search_bloc.dart';
import 'package:api_catalog/data/product_api.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final String productJson = File('test/fixtures/product.json').readAsStringSync();

/// A search page with one product whose title is [title].
String pageWith(String title) {
  final product = productJson.replaceFirst('Essence Mascara Lash Princess', title);
  return '{"products": [$product], "total": 1, "skip": 0, "limit": 30}';
}

const emptyPage = '{"products": [], "total": 0, "skip": 0, "limit": 0}';

/// Answers every search with a product named after the query, after
/// [delay]. This plays the part of DummyJSON's `?delay=3000` without a network.
ProductApi delayedSearchApi({Duration delay = Duration.zero}) => ProductApi(
      client: MockClient((request) async {
        if (delay > Duration.zero) await Future<void>.delayed(delay);
        final q = request.url.queryParameters['q']!;
        return http.Response(pageWith('Result for $q'), 200);
      }),
    );

void main() {
  blocTest<SearchBloc, SearchState>(
    "SearchSubmitted('phone') gives loading then results",
    build: () => SearchBloc(delayedSearchApi()),
    act: (bloc) => bloc.add(const SearchSubmitted('phone')),
    expect: () => [
      isA<SearchLoading>(),
      isA<SearchResults>()
          .having((s) => s.products.single.title, 'title', 'Result for phone'),
    ],
  );

  blocTest<SearchBloc, SearchState>(
    "SearchSubmitted(' ') gives only SearchIdle (no request)",
    build: () => SearchBloc(ProductApi(
      client: MockClient((_) async => fail('a blank query must not hit the API')),
    )),
    act: (bloc) => bloc.add(const SearchSubmitted(' ')),
    expect: () => [isA<SearchIdle>()],
  );

  blocTest<SearchBloc, SearchState>(
    'zero results is SearchEmpty, not an error',
    build: () => SearchBloc(ProductApi(
      client: MockClient((_) async => http.Response(emptyPage, 200)),
    )),
    act: (bloc) => bloc.add(const SearchSubmitted('zzzz')),
    expect: () => [
      isA<SearchLoading>(),
      isA<SearchEmpty>().having((s) => s.query, 'query', 'zzzz'),
    ],
  );

  blocTest<SearchBloc, SearchState>(
    'a failed request is SearchError; SearchCleared goes back to SearchIdle',
    build: () => SearchBloc(ProductApi(
      client: MockClient((_) async => throw http.ClientException('offline')),
    )),
    act: (bloc) async {
      bloc.add(const SearchSubmitted('phone'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const SearchCleared());
    },
    expect: () => [
      isA<SearchLoading>(),
      isA<SearchError>().having((s) => s.message, 'message', contains('No internet')),
      isA<SearchIdle>(),
    ],
  );

  group('T15: a new search cancels the old one', () {
    // Both answers take 300 ms. "phone" is typed first, "laptop" 50 ms later,
    // so phone's answer arrives first.
    Future<void> phoneThenLaptop(SearchBloc bloc) async {
      bloc.add(const SearchSubmitted('phone'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      bloc.add(const SearchSubmitted('laptop'));
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }

    blocTest<SearchBloc, SearchState>(
      'restartable(): only laptop results ever appear',
      build: () => SearchBloc(delayedSearchApi(delay: const Duration(milliseconds: 300))),
      act: phoneThenLaptop,
      expect: () => [
        isA<SearchLoading>(),
        // the second SearchLoading equals the first const one, so Bloc skips it
        isA<SearchResults>()
            .having((s) => s.products.single.title, 'title', 'Result for laptop'),
      ],
    );

    // For comparison: Bloc's default transformer is concurrent (the same as
    // `concurrent()` from bloc_concurrency). Nothing is cancelled, so the old
    // phone results flash on screen before the laptop results replace them.
    blocTest<SearchBloc, SearchState>(
      'default (concurrent) transformer: phone results show up first',
      build: () => SearchBloc(
        delayedSearchApi(delay: const Duration(milliseconds: 300)),
        submitTransformer: concurrent(),
      ),
      act: phoneThenLaptop,
      expect: () => [
        isA<SearchLoading>(),
        isA<SearchResults>()
            .having((s) => s.products.single.title, 'title', 'Result for phone'),
        isA<SearchResults>()
            .having((s) => s.products.single.title, 'title', 'Result for laptop'),
      ],
    );
  });
}
