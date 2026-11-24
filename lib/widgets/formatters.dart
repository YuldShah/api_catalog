/// Small display helpers shared by the screens. No intl package needed.
library;

String formatPrice(double price) => '\$${price.toStringAsFixed(2)}';

String formatRating(double rating) => rating.toStringAsFixed(1);

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `2025-04-30T09:41:02Z` -> `Apr 30, 2025`.
String formatDate(DateTime date) {
  final d = date.toLocal();
  return '${_months[d.month - 1]} ${d.day}, ${d.year}';
}
