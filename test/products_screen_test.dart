import 'dart:io';

import 'package:api_catalog/cubit/categories_cubit.dart';
import 'package:api_catalog/cubit/products_cubit.dart';
import 'package:api_catalog/data/product_api.dart';
import 'package:api_catalog/screens/products_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

final String productJson = File('test/fixtures/product.json').readAsStringSync();

Widget app(ProductApi api) => RepositoryProvider.value(
      value: api,
      child: MaterialApp(
        home: MultiBlocProvider(
          providers: [
            BlocProvider(create: (c) => ProductsCubit(c.read<ProductApi>())..load()),
            BlocProvider(create: (c) => CategoriesCubit(c.read<ProductApi>())..load()),
          ],
          child: const ProductsScreen(),
        ),
      ),
    );

void main() {
  testWidgets('loaded state draws the row and "Load more (1 of 194)"', (tester) async {
    final api = ProductApi(
      client: MockClient((request) async => request.url.path == '/products/category-list'
          ? http.Response('["beauty","home-decoration"]', 200)
          : http.Response(
              '{"products": [$productJson], "total": 194, "skip": 0, "limit": 20}', 200)),
    );

    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();

    expect(find.text('Essence Mascara Lash Princess'), findsOneWidget);
    expect(find.text(r'$9.99 · ★ 2.6'), findsOneWidget);
    expect(find.text('Load more (1 of 194)'), findsOneWidget);
    // The test environment can't load images: errorBuilder shows an icon
    // instead of a red error box.
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    // Stretch 1: the chip row, with readable labels.
    expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Home Decoration'), findsOneWidget);
  });

  testWidgets('error state shows the message and a Retry button that reloads', (tester) async {
    var calls = 0;
    final api = ProductApi(
      client: MockClient((request) async {
        if (request.url.path == '/products/category-list') {
          return http.Response('["beauty"]', 200);
        }
        calls++;
        if (calls == 1) throw http.ClientException('offline');
        return http.Response(
            '{"products": [$productJson], "total": 1, "skip": 0, "limit": 20}', 200);
      }),
    );

    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();
    expect(find.textContaining('No internet connection'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Essence Mascara Lash Princess'), findsOneWidget);
    // total == 1, so hasMore is false and the button is gone.
    expect(find.textContaining('Load more'), findsNothing);
  });
}
