import 'dart:async';
import 'dart:io';

import 'package:api_catalog/cubit/details_cubit.dart';
import 'package:api_catalog/cubit/products_cubit.dart';
import 'package:api_catalog/data/product_api.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final String productJson = File('test/fixtures/product.json').readAsStringSync();

/// A page of [count] copies of the fixture product.
String pageJson({int count = 1, required int total, int skip = 0}) =>
    '{"products": [${List.filled(count, productJson).join(',')}], '
    '"total": $total, "skip": $skip, "limit": $count}';

/// A fake ProductApi: the real class with a MockClient inside, so no network.
ProductApi fakeApi(Future<http.Response> Function(http.Request) handler) =>
    ProductApi(client: MockClient(handler));

void main() {
  group('ProductsCubit.load', () {
    blocTest<ProductsCubit, ProductsState>(
      'success gives [loading, loaded]',
      build: () => ProductsCubit(fakeApi((_) async => http.Response(pageJson(total: 194), 200))),
      act: (cubit) => cubit.load(),
      expect: () => [isA<ProductsLoading>(), isA<ProductsLoaded>()],
      verify: (cubit) {
        final state = cubit.state as ProductsLoaded;
        expect(state.products.single.title, 'Essence Mascara Lash Princess');
        expect(state.total, 194);
        expect(state.hasMore, isTrue);
      },
    );

    blocTest<ProductsCubit, ProductsState>(
      'failure gives [loading, error]',
      build: () => ProductsCubit(fakeApi((_) async => http.Response('{}', 500))),
      act: (cubit) => cubit.load(),
      expect: () => [
        isA<ProductsLoading>(),
        isA<ProductsError>().having((s) => s.message, 'message', contains('500')),
      ],
    );
  });

  test('leaving the screen mid-request (close) does not throw: isClosed guard', () async {
    final slowAnswer = Completer<http.Response>();
    final cubit = ProductsCubit(fakeApi((_) => slowAnswer.future));

    final loading = cubit.load(); // like ?delay=3000: the answer is still on its way
    await cubit.close(); // the user pressed back; BlocProvider closes the Cubit
    slowAnswer.complete(http.Response(pageJson(total: 194), 200));

    // Without `if (isClosed) return;` this would fail with
    // StateError('Cannot emit new states after calling close').
    await expectLater(loading, completes);
  });

  group('ProductsCubit.loadMore', () {
    blocTest<ProductsCubit, ProductsState>(
      'appends the next page, asked for with skip = products.length',
      build: () => ProductsCubit(fakeApi((request) async {
        final skip = int.parse(request.url.queryParameters['skip']!);
        return http.Response(pageJson(count: 2, total: 3, skip: skip), 200);
      }), pageSize: 2),
      act: (cubit) async {
        await cubit.load();
        await cubit.loadMore();
      },
      skip: 2, // loading + first page
      expect: () => [
        isA<ProductsLoaded>().having((s) => s.isLoadingMore, 'isLoadingMore', isTrue),
        isA<ProductsLoaded>()
            .having((s) => s.products.length, 'products', 4)
            .having((s) => s.isLoadingMore, 'isLoadingMore', isFalse),
      ],
    );

    test('a second tap while a page is loading sends no second request', () async {
      var requests = 0;
      final nextPage = Completer<http.Response>();
      final cubit = ProductsCubit(fakeApi((request) {
        requests++;
        return request.url.queryParameters['skip'] == '0'
            ? Future.value(http.Response(pageJson(total: 194), 200))
            : nextPage.future;
      }));

      await cubit.load();
      expect(requests, 1);

      final first = cubit.loadMore();
      final second = cubit.loadMore(); // tapped again before the page arrived
      await pumpEventQueue();
      expect(requests, 2, reason: 'only one Load more request may be sent');

      nextPage.complete(http.Response(pageJson(total: 194, skip: 1), 200));
      await Future.wait([first, second]);
      expect((cubit.state as ProductsLoaded).products, hasLength(2));
      await cubit.close();
    });
  });

  group('DetailsCubit', () {
    blocTest<DetailsCubit, DetailsState>(
      'loads one product with its reviews',
      build: () => DetailsCubit(
        fakeApi((request) async {
          expect(request.url.path, '/products/1');
          return http.Response(productJson, 200);
        }),
        1,
      ),
      act: (cubit) => cubit.load(),
      expect: () => [
        isA<DetailsLoading>(),
        isA<DetailsLoaded>().having((s) => s.product.reviews.length, 'reviews', 3),
      ],
    );
  });
}
