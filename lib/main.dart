import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'cubit/categories_cubit.dart';
import 'cubit/products_cubit.dart';
import 'data/product_api.dart';
import 'data/product_cache.dart';
import 'screens/products_screen.dart';

void main() {
  runApp(const CatalogApp());
}

class CatalogApp extends StatelessWidget {
  const CatalogApp({super.key});

  @override
  Widget build(BuildContext context) {
    // One ProductApi for the whole app. Every screen gets it through
    // context.read<ProductApi>() when it creates its Cubit or Bloc.
    return RepositoryProvider(
      // SEARCH_DELAY_MS is 0 unless you run with
      // --dart-define=SEARCH_DELAY_MS=3000 to see the T15 cancel by eye.
      create: (_) => ProductApi(
        searchDelayMs: const int.fromEnvironment('SEARCH_DELAY_MS'),
      ),
      dispose: (api) => api.close(),
      child: MaterialApp(
        title: 'API Catalog',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (c) => ProductsCubit(
                c.read<ProductApi>(),
                cache: PrefsProductCache(), // Stretch 2: offline copy
              )..load(),
            ),
            BlocProvider(
              create: (c) => CategoriesCubit(c.read<ProductApi>())..load(), // Stretch 1
            ),
          ],
          child: const ProductsScreen(),
        ),
      ),
    );
  }

  static ThemeData _theme(Brightness brightness) => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1F7A6D), // the handout's teal
          brightness: brightness,
        ),
      );
}
