/// One customer review inside a product's `reviews` list.
///
/// JSON shape:
/// `{"rating": 3, "comment": "...", "date": "2025-04-30T09:41:02.053Z",
///   "reviewerName": "...", "reviewerEmail": "..."}`
class Review {
  const Review({
    required this.rating,
    required this.comment,
    required this.reviewerName,
    required this.date,
  });

  /// Whole stars, 1 to 5.
  final int rating;
  final String comment;
  final String reviewerName;
  final DateTime date;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        // A JSON number could be 4 or 4.0; go through num so both work.
        rating: (json['rating'] as num).toInt(),
        comment: json['comment'] as String,
        reviewerName: json['reviewerName'] as String,
        // ISO-8601 string -> DateTime. Throws FormatException if malformed.
        date: DateTime.parse(json['date'] as String),
      );

  /// Stretch 2 (offline copy): the same keys fromJson reads.
  Map<String, dynamic> toJson() => {
        'rating': rating,
        'comment': comment,
        'reviewerName': reviewerName,
        'date': date.toIso8601String(),
      };
}
