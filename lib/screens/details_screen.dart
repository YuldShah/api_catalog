import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/details_cubit.dart';
import '../data/product_api.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../widgets/formatters.dart';
import '../widgets/message_view.dart';
import '../widgets/star_rating.dart';

/// Screen 2: one product with its images, description, dimensions and
/// reviews, fed by its own [DetailsCubit].
class DetailsScreen extends StatelessWidget {
  const DetailsScreen({super.key, required this.title});

  /// Shown in the app bar while the full product loads.
  final String title;

  /// Creates the route together with the Cubit that belongs to it. When the
  /// user goes back, BlocProvider closes the Cubit.
  static Route<void> route(Product product) => MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (c) => DetailsCubit(c.read<ProductApi>(), product.id)..load(),
          child: DetailsScreen(title: product.title),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title, overflow: TextOverflow.ellipsis)),
      body: BlocBuilder<DetailsCubit, DetailsState>(
        builder: (context, state) => switch (state) {
          DetailsLoading() => const Center(child: CircularProgressIndicator()),
          DetailsError(:final message) => MessageView(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load this product',
              message: message,
              actionLabel: 'Retry',
              onAction: () => context.read<DetailsCubit>().load(),
            ),
          DetailsLoaded(:final product) => _DetailsBody(product),
        },
      ),
    );
  }
}

class _DetailsBody extends StatelessWidget {
  const _DetailsBody(this.product);

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final d = product.dimensions;
    final images = product.images.isNotEmpty ? product.images : [product.thumbnail];

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        _ImageGallery(images),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (product.brand != null)
                Text(product.brand!,
                    style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
              Text(product.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(formatPrice(product.price),
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 16),
                  StarRating(product.rating),
                  const SizedBox(width: 6),
                  Text(formatRating(product.rating),
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
                ],
              ),
              if (product.tags.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in product.tags)
                      Chip(label: Text(tag), visualDensity: VisualDensity.compact),
                  ],
                ),
              ],
              const _SectionTitle('Description'),
              Text(product.description, style: theme.textTheme.bodyMedium),
              const _SectionTitle('Dimensions'),
              Row(
                children: [
                  _Dimension('Width', d.width),
                  _Dimension('Height', d.height),
                  _Dimension('Depth', d.depth),
                ],
              ),
              _SectionTitle('Reviews (${product.reviews.length})'),
              if (product.reviews.isEmpty)
                Text('No reviews yet.', style: theme.textTheme.bodyMedium?.copyWith(color: muted))
              else
                for (final review in product.reviews) _ReviewCard(review),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

class _Dimension extends StatelessWidget {
  const _Dimension(this.label, this.value);

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(value.toStringAsFixed(2), style: theme.textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard(this.review);

  final Review review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StarRating(review.rating.toDouble(), size: 18),
                const Spacer(),
                Text(formatDate(review.date),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 6),
            Text(review.reviewerName,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(review.comment, style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// Swipeable product images with a `1 / 3` counter.
class _ImageGallery extends StatefulWidget {
  const _ImageGallery(this.images);

  final List<String> images;

  @override
  State<_ImageGallery> createState() => _ImageGalleryState();
}

class _ImageGalleryState extends State<_ImageGallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 280,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: widget.images.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => Container(
              color: scheme.surfaceContainerLow,
              child: Image.network(
                widget.images[i],
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                errorBuilder: (context, error, stackTrace) => Center(
                  child: Icon(Icons.image_not_supported_outlined, size: 64, color: scheme.outline),
                ),
              ),
            ),
          ),
          if (widget.images.length > 1)
            Positioned(
              right: 12,
              bottom: 12,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.inverseSurface.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Text(
                    '${_page + 1} / ${widget.images.length}',
                    style: TextStyle(color: scheme.onInverseSurface, fontSize: 12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
