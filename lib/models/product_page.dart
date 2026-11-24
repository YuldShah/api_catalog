import 'product.dart';

/// The wrapper the list and search endpoints return:
/// `{"products": [...], "total": 194, "skip": 0, "limit": 30}`.
class ProductPage {
  const ProductPage({
    required this.products,
    required this.total,
    required this.skip,
    required this.limit,
  });

  final List<Product> products;

  /// How many products exist on the server in total (not just this page).
  final int total;
  final int skip;
  final int limit;

  factory ProductPage.fromJson(Map<String, dynamic> json) => ProductPage(
        products: (json['products'] as List)
            .map((e) => Product.fromJson(e as Map<String, dynamic>))
            .toList(),
        total: json['total'] as int,
        skip: json['skip'] as int,
        limit: json['limit'] as int,
      );

  /// Stretch 2 (offline copy).
  Map<String, dynamic> toJson() => {
        'products': [for (final p in products) p.toJson()],
        'total': total,
        'skip': skip,
        'limit': limit,
      };
}
