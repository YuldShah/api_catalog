import 'review.dart';

class Dimensions {
  const Dimensions({required this.width, required this.height, required this.depth});

  final double width;
  final double height;
  final double depth;

  factory Dimensions.fromJson(Map<String, dynamic> json) => Dimensions(
        width: (json['width'] as num).toDouble(), // 1. numbers: num -> double
        height: (json['height'] as num).toDouble(),
        depth: (json['depth'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'width': width, 'height': height, 'depth': depth};
}

class Product {
  const Product({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.rating,
    required this.tags,
    required this.thumbnail,
    required this.images,
    required this.dimensions,
    required this.reviews,
    this.brand,
  });

  final int id;
  final String title;
  final String description;
  final double price;
  final double rating;
  final String? brand; // 2. not every product has one
  final List<String> tags;
  final String thumbnail;
  final List<String> images;
  final Dimensions dimensions;
  final List<Review> reviews;

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: json['id'] as int,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        price: (json['price'] as num).toDouble(),
        rating: (json['rating'] as num).toDouble(),
        brand: json['brand'] as String?, // 2. missing key -> null
        // 3. List<dynamic> -> List<String>. Decision (T6): a missing `tags`
        // key means "no tags", so it becomes an empty list instead of a crash
        // or a nullable field the UI would have to null-check everywhere.
        tags: (json['tags'] as List?)?.cast<String>() ?? const [],
        thumbnail: json['thumbnail'] as String,
        images: (json['images'] as List?)?.cast<String>() ?? const [],
        // 4. nested object -> its own class with its own fromJson.
        dimensions: Dimensions.fromJson(json['dimensions'] as Map<String, dynamic>),
        // 3. list of objects -> map each element through Review.fromJson.
        reviews: (json['reviews'] as List? ?? const [])
            .map((e) => Review.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// Stretch 2 (offline copy): written by hand, the mirror of fromJson.
  /// `brand` is left out when null, exactly like DummyJSON does.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'price': price,
        'rating': rating,
        if (brand != null) 'brand': brand,
        'tags': tags,
        'thumbnail': thumbnail,
        'images': images,
        'dimensions': dimensions.toJson(),
        'reviews': [for (final r in reviews) r.toJson()],
      };
}
