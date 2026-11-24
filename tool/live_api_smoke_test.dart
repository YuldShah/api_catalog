// Live smoke test of ProductApi against the REAL DummyJSON (needs internet).
// Not part of the offline suite in test/. Run it on purpose:
//
//   flutter test tool/live_api_smoke_test.dart --reporter expanded
// ignore_for_file: avoid_print
library;

import 'package:api_catalog/data/product_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final api = ProductApi();
  tearDownAll(api.close);

  test('live: every endpoint parses into models', () async {
    final page = await api.getProducts();
    print('getProducts(): ${page.products.length} of ${page.total}, '
        'first = ${page.products.first.title}');
    expect(page.products, hasLength(20));

    // limit=0 asks DummyJSON for everything: every product must parse.
    final all = await api.getProducts(limit: 0);
    print('getProducts(limit: 0): parsed ${all.products.length} of ${all.total}, '
        '${all.products.where((p) => p.brand == null).length} without brand, '
        '${all.products.fold<int>(0, (n, p) => n + p.reviews.length)} reviews');
    expect(all.products, hasLength(all.total));

    final next = await api.getProducts(skip: 20);
    print('getProducts(skip: 20): first = ${next.products.first.title} (id ${next.products.first.id})');
    expect(next.products.first.id, 21);

    final one = await api.getProduct(1);
    print('getProduct(1): ${one.title}, \$${one.price}, ${one.reviews.length} reviews, '
        '${one.images.length} image(s)');
    expect(one.reviews, isNotEmpty);

    final found = await api.search('phone');
    print('search(phone): ${found.total} results');
    expect(found.products, isNotEmpty);

    final none = await api.search('zzzqqq');
    print('search(zzzqqq): ${none.total} results (SearchEmpty)');
    expect(none.products, isEmpty);

    final categories = await api.getCategories();
    print('getCategories(): ${categories.length}, e.g. ${categories.take(4).join(', ')}');
    final laptops = await api.getProducts(category: 'laptops');
    print('getProducts(category: laptops): ${laptops.total} products');
    expect(laptops.products, isNotEmpty);

    // Brand is really missing on some products: the model must not crash.
    final groceries = await api.getProducts(category: 'groceries', limit: 5);
    print('groceries brands: ${groceries.products.map((p) => p.brand).toList()}');

    try {
      await api.getProduct(0);
      fail('expected ApiException');
    } on ApiException catch (e) {
      print('getProduct(0): ApiException("$e")');
    }
  }, timeout: const Timeout(Duration(seconds: 60)));
}
