// Tests for the stretch goals: 1 (categories) and 2 (offline copy).
import 'dart:convert';
import 'dart:io';

import 'package:api_catalog/cubit/categories_cubit.dart';
import 'package:api_catalog/cubit/products_cubit.dart';
import 'package:api_catalog/data/product_api.dart';
import 'package:api_catalog/data/product_cache.dart';
import 'package:api_catalog/models/product.dart';
import 'package:api_catalog/models/product_page.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final String productJson = File('test/fixtures/product.json').readAsStringSync();
String pageJson({int total = 1}) =>
    '{"products": [$productJson], "total": $total, "skip": 0, "limit": 20}';

/// In-memory stand-in for shared_preferences.
class MemoryCache implements ProductCache {
  final saved = <String, CachedPage>{};

  @override
  Future<void> save(String key, ProductPage page) async =>
      saved[key] = CachedPage(page, DateTime(2026, 11, 24, 14, 3));

  @override
  Future<CachedPage?> read(String key) async => saved[key];
}

void main() {
  group('Stretch 1: categories', () {
    test('getCategories reads the bare JSON list from /products/category-list', () async {
      late Uri requested;
      final api = ProductApi(client: MockClient((request) async {
        requested = request.url;
        return http.Response('["beauty","home-decoration"]', 200);
      }));

      expect(await api.getCategories(), ['beauty', 'home-decoration']);
      expect(requested.path, '/products/category-list');
    });

    test('getProducts(category:) pages /products/category/{slug}', () async {
      late Uri requested;
      final api = ProductApi(client: MockClient((request) async {
        requested = request.url;
        return http.Response(pageJson(), 200);
      }));

      await api.getProducts(category: 'beauty', skip: 20);
      expect(requested.path, '/products/category/beauty');
      expect(requested.queryParameters, {'limit': '20', 'skip': '20'});
    });

    blocTest<CategoriesCubit, CategoriesState>(
      'CategoriesCubit loads the chips, then select() marks one',
      build: () => CategoriesCubit(ProductApi(
        client: MockClient((_) async => http.Response('["beauty","laptops"]', 200)),
      )),
      act: (cubit) async {
        await cubit.load();
        cubit.select('laptops');
      },
      expect: () => [
        isA<CategoriesLoading>(),
        isA<CategoriesLoaded>().having((s) => s.selected, 'selected', isNull),
        isA<CategoriesLoaded>().having((s) => s.selected, 'selected', 'laptops'),
      ],
    );

    blocTest<ProductsCubit, ProductsState>(
      'ProductsCubit.showCategory reloads from the category endpoint',
      build: () => ProductsCubit(ProductApi(client: MockClient((request) async {
        expect(request.url.path, '/products/category/beauty');
        return http.Response(pageJson(total: 5), 200);
      }))),
      act: (cubit) => cubit.showCategory('beauty'),
      expect: () => [
        isA<ProductsLoading>(),
        isA<ProductsLoaded>().having((s) => s.total, 'total', 5),
      ],
      verify: (cubit) => expect(cubit.category, 'beauty'),
    );
  });

  group('Stretch 2: offline copy', () {
    test('toJson is the mirror of fromJson (hand-written round trip)', () {
      final original = Product.fromJson(jsonDecode(productJson) as Map<String, dynamic>);
      final copy = Product.fromJson(
          jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>);

      expect(copy.title, original.title);
      expect(copy.price, original.price);
      expect(copy.brand, original.brand);
      expect(copy.tags, original.tags);
      expect(copy.images, original.images);
      expect(copy.dimensions.depth, original.dimensions.depth);
      expect(copy.reviews.map((r) => r.date), original.reviews.map((r) => r.date));
    });

    test('a successful load saves the first page', () async {
      final cache = MemoryCache();
      final cubit = ProductsCubit(
        ProductApi(client: MockClient((_) async => http.Response(pageJson(total: 194), 200))),
        cache: cache,
      );

      await cubit.load();
      expect(cache.saved['all']?.page.products.single.id, 1);
      await cubit.close();
    });

    blocTest<ProductsCubit, ProductsState>(
      'no network + a saved copy gives [loading, loaded(offline)] instead of an error',
      build: () {
        final cache = MemoryCache();
        cache.saved['all'] = CachedPage(
          ProductPage.fromJson(jsonDecode(pageJson(total: 194)) as Map<String, dynamic>),
          DateTime(2026, 11, 24, 14, 3),
        );
        return ProductsCubit(
          ProductApi(client: MockClient((_) async => throw http.ClientException('offline'))),
          cache: cache,
        );
      },
      act: (cubit) => cubit.load(),
      expect: () => [
        isA<ProductsLoading>(),
        isA<ProductsLoaded>()
            .having((s) => s.isOffline, 'isOffline', isTrue)
            .having((s) => s.products.length, 'products', 1)
            .having((s) => s.hasMore, 'hasMore', isFalse) // no Load more offline
            .having((s) => s.offlineReason, 'reason', contains('No internet')),
      ],
    );
  });
}
