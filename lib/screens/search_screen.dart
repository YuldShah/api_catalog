import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/search_bloc.dart';
import '../data/product_api.dart';
import '../widgets/message_view.dart';
import '../widgets/product_tile.dart';

/// Screen 3: search. The text field only adds events to [SearchBloc]; the
/// body draws one designed view per [SearchState].
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  static Route<void> route() => MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (c) => SearchBloc(c.read<ProductApi>()),
          child: const SearchScreen(),
        ),
      );

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => context.read<SearchBloc>().add(SearchSubmitted(_controller.text));

  void _clear() {
    _controller.clear();
    context.read<SearchBloc>().add(const SearchCleared());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _submit(),
          decoration: const InputDecoration(
            hintText: 'Search products',
            border: InputBorder.none,
          ),
          style: theme.textTheme.titleMedium,
        ),
        actions: [
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => _controller.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _clear,
                  ),
          ),
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search_rounded),
            onPressed: _submit,
          ),
        ],
      ),
      body: BlocBuilder<SearchBloc, SearchState>(
        builder: (context, state) => switch (state) {
          SearchIdle() => const MessageView(
              icon: Icons.manage_search_rounded,
              title: 'Search the catalogue',
              message: 'Type a word like "phone", "laptop" or "lipstick" and press search.',
            ),
          SearchLoading() => const Center(child: CircularProgressIndicator()),
          SearchResults(:final products) => ListView.separated(
              itemCount: products.length + 1,
              separatorBuilder: (_, i) =>
                  i == 0 ? const SizedBox.shrink() : const Divider(height: 1, indent: 86),
              itemBuilder: (_, i) => i == 0
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(
                        '${products.length} ${products.length == 1 ? 'result' : 'results'}',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    )
                  : ProductTile(products[i - 1]),
            ),
          SearchEmpty(:final query) => MessageView(
              icon: Icons.search_off_rounded,
              title: 'No products match "$query"',
              message: 'Check the spelling or try a shorter, more general word.',
            ),
          SearchError(:final message) => MessageView(
              icon: Icons.cloud_off_rounded,
              title: 'Search failed',
              message: message,
              actionLabel: 'Retry',
              onAction: _submit,
            ),
        },
      ),
    );
  }
}
