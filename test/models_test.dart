import 'dart:convert';
import 'dart:io';

import 'package:api_catalog/models/product.dart';
import 'package:api_catalog/models/product_page.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fixture() =>
    jsonDecode(File('test/fixtures/product.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('Product.fromJson parses the saved DummyJSON fixture', () {
    final product = Product.fromJson(_fixture());

    expect(product.id, 1);
    expect(product.title, 'Essence Mascara Lash Princess');
    expect(product.price, isA<double>());
    expect(product.price, 9.99);
    expect(product.brand, 'Essence');
    expect(product.tags, ['beauty', 'mascara']);
    expect(product.dimensions.width, 15.14);
    expect(product.reviews, hasLength(3));
    expect(product.reviews.first.reviewerName, 'Eleanor Collins');
    expect(product.reviews.first.date, DateTime.utc(2025, 4, 30, 9, 41, 2, 53));
  });

  test('missing brand and tags do not crash: brand is null, tags is empty', () {
    // Hand-written map: no "brand", no "tags", no "reviews", and integer
    // numbers where the fixture has decimals.
    final product = Product.fromJson({
      'id': 99,
      'title': 'Plain Box',
      'price': 10, // an int: `as double` would throw here
      'rating': 4,
      'thumbnail': 'https://example.com/box.png',
      'dimensions': {'width': 1, 'height': 2.5, 'depth': 3},
    });

    expect(product.brand, isNull);
    // Decision: a product without the `tags` key simply has no tags.
    expect(product.tags, isEmpty);
    expect(product.reviews, isEmpty);
    expect(product.price, 10.0);
    expect(product.dimensions.width, 1.0);
  });

  test('ProductPage.fromJson reuses Product.fromJson for every item', () {
    final page = ProductPage.fromJson({
      'products': [_fixture(), _fixture()],
      'total': 194,
      'skip': 0,
      'limit': 2,
    });

    expect(page.products, hasLength(2));
    expect(page.products.first.title, 'Essence Mascara Lash Princess');
    expect(page.total, 194);
    expect(page.limit, 2);
  });
}
