import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/products_cubit.dart';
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
      body: BlocBuilder<ProductsCubit, ProductsState>(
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
    return RefreshIndicator(
      onRefresh: cubit.refresh, // pull down -> first page again
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: products.length + 1, // + the footer row
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 86),
        itemBuilder: (_, i) => i < products.length
            ? ProductTile(products[i])
            : _LoadMoreFooter(state),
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
          'All ${state.total} products shown',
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
