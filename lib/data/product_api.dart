import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/product.dart';
import '../models/product_page.dart';

/// The only error type that leaves this file. [message] is a sentence a user
/// can read on screen.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Every DummyJSON call lives here. Everything above this class gets models
/// or an [ApiException], never an `http.Response` or a `Map`.
class ProductApi {
  ProductApi({
    http.Client? client, // 1. injected: tests pass a MockClient
    this.timeout = const Duration(seconds: 10),
    this.searchDelayMs = 0,
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// How long one request may take before it becomes an [ApiException].
  final Duration timeout;

  /// T15 only: when > 0, search asks DummyJSON to wait this many ms
  /// (`&delay=3000`) so the cancel of an old search can be seen by eye.
  /// It stays 0 unless the app is started with
  /// `--dart-define=SEARCH_DELAY_MS=3000` (see `main.dart`).
  final int searchDelayMs;

  static const _host = 'dummyjson.com';

  /// One page of the catalogue: `/products?limit=..&skip=..`.
  /// Stretch 1: with a [category] slug the page comes from
  /// `/products/category/{slug}` instead (same paging, same JSON shape).
  Future<ProductPage> getProducts({int limit = 20, int skip = 0, String? category}) async {
    final path = category == null ? '/products' : '/products/category/$category';
    final uri = Uri.https(_host, path, {'limit': '$limit', 'skip': '$skip'}); // 2.
    return _parse(await _get(uri), ProductPage.fromJson);
  }

  /// Stretch 1: the category slugs, `/products/category-list`.
  /// This endpoint answers with a bare JSON list: `["beauty", "fragrances", ...]`.
  Future<List<String>> getCategories() async {
    final json = await _getJson(Uri.https(_host, '/products/category-list'));
    try {
      return List<String>.from(json as List); // checks every element is a String
    } on TypeError {
      throw const ApiException('The server sent data in a shape the app does not expect.');
    }
  }

  /// One product with its images and reviews: `/products/{id}`.
  Future<Product> getProduct(int id) async {
    final uri = Uri.https(_host, '/products/$id');
    return _parse(await _get(uri), Product.fromJson);
  }

  /// Full-text search: `/products/search?q=..`. `Uri.https` encodes spaces
  /// and symbols in the query for us.
  Future<ProductPage> search(String query) async {
    final uri = Uri.https(_host, '/products/search', {
      'q': query,
      if (searchDelayMs > 0) 'delay': '$searchDelayMs',
    });
    return _parse(await _get(uri), ProductPage.fromJson);
  }

  /// GET that must answer with a JSON object.
  Future<Map<String, dynamic>> _get(Uri uri) async {
    final json = await _getJson(uri);
    if (json is Map<String, dynamic>) return json;
    // Valid JSON, but not an object (for example a bare list or string).
    throw const ApiException('The server sent a reply the app could not read.');
  }

  /// The one place that sends a request and decodes JSON.
  Future<Object?> _getJson(Uri uri) async {
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
          'The server took too long to answer. Check your connection and try again.');
    } on http.ClientException {
      // http wraps "no network", DNS failures and dropped sockets in this.
      throw const ApiException('No internet connection. Check your network and try again.');
    }

    if (response.statusCode != 200) { // 3. status before body
      throw ApiException(_messageFor(response.statusCode));
    }

    try {
      return jsonDecode(response.body); // 4. the only jsonDecode of a response
    } on FormatException {
      throw const ApiException('The server sent a reply the app could not read.');
    }
  }

  /// Runs a model's `fromJson` and turns a wrong shape (missing key, wrong
  /// type, bad date) into an [ApiException] instead of a crash.
  T _parse<T>(Map<String, dynamic> json, T Function(Map<String, dynamic>) fromJson) {
    try {
      return fromJson(json);
    } on TypeError {
      throw const ApiException('The server sent data in a shape the app does not expect.');
    } on FormatException {
      throw const ApiException('The server sent data in a shape the app does not expect.');
    }
  }

  /// Closes the underlying HTTP client (called when the app is torn down).
  void close() => _client.close();

  static String _messageFor(int status) => switch (status) {
        404 => 'Nothing was found here (error 404).',
        429 => 'Too many requests. Wait a moment and try again (error 429).',
        >= 500 => 'The server is having trouble right now (error $status). Try again later.',
        _ => 'The server answered with an unexpected status (error $status).',
      };
}
