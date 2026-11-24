import 'dart:async';
import 'dart:io';

import 'package:api_catalog/data/product_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The saved real response for /products/1 (see test/fixtures).
final String productJson = File('test/fixtures/product.json').readAsStringSync();

/// The fixture wrapped the way the list endpoint wraps products.
String pageJson({int total = 1}) =>
    '{"products": [$productJson], "total": $total, "skip": 0, "limit": 20}';

void main() {
  test('getProducts parses a page that holds the fixture', () async {
    late Uri requested;
    final api = ProductApi(
      client: MockClient((request) async {
        requested = request.url;
        return http.Response(pageJson(), 200);
      }),
    );

    final page = await api.getProducts();

    expect(page.products, hasLength(1));
    expect(page.products.single.title, 'Essence Mascara Lash Princess');
    expect(page.total, 1);
    expect(requested.host, 'dummyjson.com');
    expect(requested.path, '/products');
    expect(requested.queryParameters, {'limit': '20', 'skip': '0'});
  });

  test('getProduct throws ApiException on a 404', () async {
    final api = ProductApi(
      client: MockClient((_) async =>
          http.Response('{"message":"Product with id \'0\' not found"}', 404)),
    );

    await expectLater(
      api.getProduct(0),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', contains('404'))),
    );
  });

  test('search sends q to /products/search and no delay by default', () async {
    late Uri requested;
    final api = ProductApi(
      client: MockClient((request) async {
        requested = request.url;
        return http.Response(pageJson(), 200);
      }),
    );

    await api.search('red lipstick');

    expect(requested.path, '/products/search');
    expect(requested.queryParameters, {'q': 'red lipstick'});
  });

  test('no network (ClientException) becomes ApiException', () async {
    final api = ProductApi(
      client: MockClient((_) async => throw http.ClientException('Failed host lookup')),
    );

    await expectLater(
      api.getProducts(),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', contains('No internet'))),
    );
  });

  test('a timeout becomes ApiException', () async {
    final api = ProductApi(
      timeout: const Duration(milliseconds: 50),
      client: MockClient((_) => Completer<http.Response>().future), // never answers
    );

    await expectLater(
      api.getProduct(1),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', contains('too long'))),
    );
  });

  test('a body that is not JSON becomes ApiException', () async {
    final api = ProductApi(
      client: MockClient((_) async => http.Response('<html>Bad gateway</html>', 200)),
    );

    await expectLater(api.getProducts(), throwsA(isA<ApiException>()));
  });

  test('JSON with the wrong shape becomes ApiException, not a TypeError', () async {
    final api = ProductApi(
      client: MockClient((_) async => http.Response('{"products": "oops"}', 200)),
    );

    await expectLater(api.getProducts(), throwsA(isA<ApiException>()));
  });
}
