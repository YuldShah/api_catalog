# api_catalog: Fetch, Parse, Emit

**Lab 11: A REST API Client with Cubit and Bloc.** Mobile Programming, New Uzbekistan University. Instructor: Mukhammadali Khayotov.

| | |
|---|---|
| Student | Shahriyor Yuldashev (ID 240416) |
| Partner | |

A small Flutter product catalogue that reads **live data** from [DummyJSON](https://dummyjson.com), a free fake REST API for testing that needs no account and no key. It has three screens:

1. **Products.** A list with a thumbnail, title, price (2 decimals) and rating (1 decimal). Below the list, **Load more (20 of 194)** fetches the next page, and pull-to-refresh reloads the first one. On an error the screen shows the message and a **Retry** button.
2. **Details.** Swipeable images, brand, price, stars, tags, description, dimensions, and every review with its stars, reviewer name and date.
3. **Search.** A text field and a clear button, with one designed view for each of the five states: idle, loading, results, empty and error. A new search cancels the old one (`restartable()`).

Stretch goals done: **1, Categories** (a chip row above the list, with its own Cubit, filtering through `/products/category/{slug}`) and **2, Offline copy** (the last good first page is saved with `shared_preferences` and shown with an offline banner when the network fails).

The rules from the handout are followed. **Models are written by hand** (no converters, no code generation). **Every network call lives in one class** (`ProductApi`). **Widgets never call the API and never touch a `Map`**: they only draw Cubit or Bloc states.

## Run it

Requires the Flutter 3.x SDK (built and tested with **Flutter 3.50.1 / Dart 3.14.0**).

```bash
flutter pub get

# The app (device, emulator or Chrome)
flutter run
# The same app with DummyJSON's 3 s delay on search, to see the T15 cancel by eye
flutter run --dart-define=SEARCH_DELAY_MS=3000

# Part 1 peek: prints 200, the title and the runtime type of `dimensions` (no phone needed)
dart run bin/peek.dart

# Static analysis and the offline test suite (no network used)
flutter analyze
flutter test

# Optional, needs internet: the live T15 cancel experiment, and a live smoke
# test that calls every endpoint and parses all 194 products
flutter test tool/t15_live_cancel_test.dart --reporter expanded
flutter test tool/live_api_smoke_test.dart --reporter expanded
```

Android release builds can reach the API because `android/app/src/main/AndroidManifest.xml` declares `<uses-permission android:name="android.permission.INTERNET"/>`.

> **Note on Flutter 3.50.** In this SDK `package:flutter/material.dart` is deprecated in favour of the `material_ui` package, which `flutter create` now adds. The app imports `package:material_ui/material_ui.dart` so that `flutter analyze` stays clean. The widgets are the same Material widgets.

## Packages

| Package | Why |
|---|---|
| `http` | GET requests. `MockClient` from `package:http/testing.dart` is used in tests |
| `flutter_bloc` (9.x) | `Cubit`, `Bloc`, `BlocProvider`, `RepositoryProvider`, `BlocBuilder` |
| `bloc_concurrency` | `restartable()` for search |
| `bloc_test` (dev) | `blocTest` |
| `material_ui` | Material widgets (see the note above) |
| `shared_preferences` | Stretch 2: the offline copy |

## Folder overview

```
bin/peek.dart                   Part 1: first raw request, printed in the terminal
lib/
  main.dart                     RepositoryProvider(ProductApi) + BlocProvider(ProductsCubit..load())
  models/                       hand-written fromJson
    product.dart                Product + Dimensions (numbers via num, nullable brand, lists, nested)
    review.dart                 Review (date via DateTime.parse)
    product_page.dart           ProductPage {products, total, skip, limit}
  data/
    product_api.dart            ProductApi (getProducts, getProduct, search, getCategories) + ApiException
    product_cache.dart          Stretch 2: offline copy in shared_preferences
  cubit/
    products_cubit.dart         load / refresh / loadMore
    products_state.dart         sealed: ProductsLoading | ProductsError | ProductsLoaded
    details_cubit.dart          loads getProduct(id)
    details_state.dart          sealed: DetailsLoading | DetailsError | DetailsLoaded
    categories_cubit.dart       Stretch 1: chip row (+ categories_state.dart)
  bloc/
    search_bloc.dart            on<SearchSubmitted>(..., transformer: restartable())
    search_event.dart           SearchSubmitted | SearchCleared
    search_state.dart           SearchIdle | SearchLoading | SearchResults | SearchEmpty | SearchError
  screens/                      products_screen.dart, details_screen.dart, search_screen.dart
  widgets/                      product_tile.dart, category_chips.dart, star_rating.dart, message_view.dart, formatters.dart
test/
  fixtures/product.json         saved real response of /products/1
  models_test.dart              fixture parsing; missing brand/tags; ProductPage
  api_test.dart                 MockClient: page, 404, search query, no network, timeout, bad JSON, wrong shape
  products_cubit_test.dart      blocTests: load success/failure, loadMore, no double request, isClosed, DetailsCubit
  products_screen_test.dart     widget tests: list row + Load more, error + Retry
  search_bloc_test.dart         blocTests: phone -> results, ' ' -> idle, empty, error/clear, T15 cancel
  screens_flow_test.dart        widget tests: details with reviews, search idle/results/empty/cleared
  stretch_test.dart             categories API/Cubit, toJson round trip, offline fallback
tool/t15_live_cancel_test.dart  live T15 experiment (not part of the offline suite)
tool/live_api_smoke_test.dart   live check of every endpoint (not part of the offline suite)
NOTES.md                        answers to every inline and checkpoint question
VERIFY.txt                      full output of pub get / analyze / test
```

## Git tags

Each part of the lab is one commit with its tag: `p1-setup`, `p2-models`, `p3-api`, `p4-cubit`, `p5-bloc`. The extra widget tests, the stretch goals and VERIFY.txt are later commits on top of `p5-bloc`. The repository is local only, with no remote.
