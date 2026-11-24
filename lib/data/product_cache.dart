import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/product_page.dart';

/// Stretch 2: the last successful first page, kept on the device so the list
/// can still show something when the network fails.
class CachedPage {
  const CachedPage(this.page, this.savedAt);

  final ProductPage page;
  final DateTime savedAt;
}

/// Where the offline copy lives. The app uses [PrefsProductCache]; tests use
/// an in-memory one.
abstract interface class ProductCache {
  Future<void> save(String key, ProductPage page);

  /// The saved page, or null if there is none (or it can't be read).
  Future<CachedPage?> read(String key);
}

/// Stores the page as a JSON string in shared_preferences, built with the
/// hand-written `toJson` methods and read back with the same `fromJson`
/// methods the API uses. Like ProductApi, it is part of the data layer: no
/// widget or Cubit ever sees the JSON.
class PrefsProductCache implements ProductCache {
  PrefsProductCache([SharedPreferencesAsync? prefs])
      : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  static String _storageKey(String key) => 'offline_products_v1_$key';

  @override
  Future<void> save(String key, ProductPage page) async {
    try {
      await _prefs.setString(
        _storageKey(key),
        jsonEncode({'savedAt': DateTime.now().toIso8601String(), 'page': page.toJson()}),
      );
    } on Exception {
      // The offline copy is a nice-to-have: never fail a load because of it.
    }
  }

  @override
  Future<CachedPage?> read(String key) async {
    try {
      final raw = await _prefs.getString(_storageKey(key));
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return CachedPage(
        ProductPage.fromJson(json['page'] as Map<String, dynamic>),
        DateTime.parse(json['savedAt'] as String),
      );
    } on Exception {
      return null; // storage unavailable or the copy is from an older format
    } on TypeError {
      return null;
    }
  }
}
