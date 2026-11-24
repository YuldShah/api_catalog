import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/products_cubit.dart';
import '../widgets/category_chips.dart';
import '../widgets/formatters.dart';
import '../widgets/message_view.dart';
import '../widgets/product_tile.dart';
import 'search_screen.dart';

/// Screen 1: the product list. It only draws [ProductsState]s and forwards
/// taps to [ProductsCubit]; it never calls the API.
class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Products'),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.of(context).push(SearchScreen.route()),
          ),
        ],
      ),
      body: Column(
        children: [
          const CategoryChips(), // Stretch 1
          Expanded(
            child: BlocBuilder<ProductsCubit, ProductsState>(
              builder: (context, state) => switch (state) { // 4. exhaustive switch
                ProductsLoading() => const Center(child: CircularProgressIndicator()),
                ProductsError(:final message) => MessageView(
                    icon: Icons.cloud_off_rounded,
                    title: 'Could not load products',
                    message: message,
                    actionLabel: 'Retry',
                    onAction: () => context.read<ProductsCubit>().load(),
                  ),
                ProductsLoaded() => _ProductList(state),
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductList extends StatelessWidget {
  const _ProductList(this.state);

  final ProductsLoaded state;

  @override
  Widget build(BuildContext context) {
    final products = state.products;
    final cubit = context.read<ProductsCubit>();
    final header = state.isOffline ? 1 : 0; // Stretch 2 banner row
    return RefreshIndicator(
      onRefresh: cubit.refresh, // pull down -> first page again
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: header + products.length + 1, // + the footer row
        separatorBuilder: (_, i) => i < header
            ? const SizedBox.shrink()
            : const Divider(height: 1, indent: 86),
        itemBuilder: (_, i) {
          if (i < header) return _OfflineBanner(state);
          final index = i - header;
          return index < products.length
              ? ProductTile(products[index])
              : _LoadMoreFooter(state);
        },
      ),
    );
  }
}

/// Stretch 2: shown above the saved copy when the network failed.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner(this.state);

  final ProductsLoaded state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, color: scheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Offline: saved copy from ${formatDateTime(state.offlineSince!)}',
                  style: text.titleSmall?.copyWith(color: scheme.onTertiaryContainer),
                ),
                if (state.offlineReason != null)
                  Text(
                    state.offlineReason!,
                    style: text.bodySmall?.copyWith(color: scheme.onTertiaryContainer),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => context.read<ProductsCubit>().load(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

/// `Load more (20 of 194)` below the last row. Gone when there is nothing
/// more to load; a spinner while a page is on its way.
class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter(this.state);

  final ProductsLoaded state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!state.hasMore) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          state.isOffline
              ? '${state.products.length} saved products shown'
              : 'All ${state.total} products shown',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        children: [
          if (state.loadMoreError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                state.loadMoreError!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton(
              // Disabled while loading: a second tap can not fire at all
              // (and the Cubit ignores it anyway).
              onPressed: state.isLoadingMore
                  ? null
                  : () => context.read<ProductsCubit>().loadMore(),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: state.isLoadingMore
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text('Load more (${state.products.length} of ${state.total})'),
            ),
          ),
        ],
      ),
    );
  }
}
