import 'package:material_ui/material_ui.dart';

import '../models/product.dart';
import '../screens/details_screen.dart';
import 'formatters.dart';

/// One row of the list: thumbnail on the left, the title, and below it
/// `$9.99 · ★ 2.6`. Tapping it opens the details screen. Used by the list
/// and by the search screen.
class ProductTile extends StatelessWidget {
  const ProductTile(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => Navigator.of(context).push(DetailsScreen.route(product)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            ProductThumbnail(url: product.thumbnail, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatPrice(product.price)} · ★ ${formatRating(product.rating)}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: theme.colorScheme.outline),
          ],
        ),
      ),
    );
  }
}

/// A rounded network image. While it loads, a soft placeholder is shown;
/// if it fails, an icon is shown via `errorBuilder` (never a red error box).
class ProductThumbnail extends StatelessWidget {
  const ProductThumbnail({super.key, required this.url, required this.size});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget box(Widget child) => Container(
          width: size,
          height: size,
          color: scheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: child,
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : box(const SizedBox.shrink()),
        errorBuilder: (context, error, stackTrace) => box(
          Icon(Icons.image_not_supported_outlined, size: size * 0.45, color: scheme.outline),
        ),
      ),
    );
  }
}
