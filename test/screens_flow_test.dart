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

/// A fake DummyJSON: list, one product, and search (empty for "zzz").
ProductApi fakeServer() => ProductApi(
      client: MockClient((request) async {
        final path = request.url.path;
        if (path == '/products/1') return http.Response(productJson, 200);
        if (path == '/products/category-list') return http.Response('["beauty"]', 200);
        if (path == '/products/search') {
          final hit = request.url.queryParameters['q'] != 'zzz';
          return http.Response(
              '{"products": [${hit ? productJson : ''}], "total": ${hit ? 1 : 0}, '
              '"skip": 0, "limit": 30}',
              200);
        }
        return http.Response(
            '{"products": [$productJson], "total": 194, "skip": 0, "limit": 20}', 200);
      }),
    );

Future<void> pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(RepositoryProvider.value(
    value: fakeServer(),
    child: MaterialApp(
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (c) => ProductsCubit(c.read<ProductApi>())..load()),
          BlocProvider(create: (c) => CategoriesCubit(c.read<ProductApi>())..load()),
        ],
        child: const ProductsScreen(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tapping a row opens details with description, dimensions and reviews',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Essence Mascara Lash Princess'));
    await tester.pumpAndSettle();

    expect(find.text('Essence'), findsOneWidget); // brand
    expect(find.text('Description'), findsOneWidget);
    expect(find.text('15.14'), findsOneWidget); // width

    // Several scrollables exist: the image PageView, and the list screen still
    // sits under the pushed route. Scroll the last vertical one: details.
    await tester.scrollUntilVisible(
      find.text('Highly impressed!'), // the last review
      200,
      scrollable: find
          .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
          .last,
    );
    expect(find.text('Reviews (3)'), findsOneWidget);
    expect(find.text('Would not recommend!'), findsOneWidget);
    expect(find.text('Eleanor Collins'), findsNWidgets(2)); // she wrote two of the three
    expect(find.text('Lucas Gordon'), findsOneWidget);
    expect(find.text('Apr 30, 2025'), findsWidgets);
  });

  testWidgets('search: idle -> results -> empty -> cleared', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.text('Search the catalogue'), findsOneWidget); // SearchIdle

    await tester.enterText(find.byType(TextField), 'mascara');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget); // SearchResults
    expect(find.text('Essence Mascara Lash Princess'), findsOneWidget); // ProductTile reused

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No products match "zzz"'), findsOneWidget); // SearchEmpty

    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Search the catalogue'), findsOneWidget); // back to SearchIdle
  });
}
