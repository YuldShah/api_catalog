import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/categories_cubit.dart';
import '../cubit/products_cubit.dart';
import 'formatters.dart';

/// Stretch 1: a horizontal row of category chips above the list. It draws
/// [CategoriesState] and, on a tap, tells both Cubits about the choice.
class CategoryChips extends StatelessWidget {
  const CategoryChips({super.key});

  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CategoriesCubit, CategoriesState>(
      builder: (context, state) => switch (state) {
        CategoriesLoading() => const SizedBox(
            height: height,
            child: Center(
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        CategoriesError() => SizedBox(
            height: height,
            child: Center(
              child: TextButton.icon(
                onPressed: () => context.read<CategoriesCubit>().load(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Categories unavailable, tap to retry'),
              ),
            ),
          ),
        CategoriesLoaded(:final categories, :final selected) => SizedBox(
            height: height,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _chip(context, label: 'All', slug: null, selected: selected == null),
                for (final slug in categories)
                  _chip(context,
                      label: formatCategory(slug), slug: slug, selected: selected == slug),
              ],
            ),
          ),
      },
    );
  }

  Widget _chip(BuildContext context,
      {required String label, required String? slug, required bool selected}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) {
          context.read<CategoriesCubit>().select(slug);
          context.read<ProductsCubit>().showCategory(slug);
        },
      ),
    );
  }
}
