# Lab 11 notes: Fetch, Parse, Emit

| | |
|---|---|
| Course | Mobile Programming, New Uzbekistan University |
| Lab | 11, A REST API Client with Cubit and Bloc |
| Instructor | Mukhammadali Khayotov |
| Student | Shahriyor Yuldashev (ID 240416) |
| Partner | |

---

## Part 1: Setup and your first request (tag `p1-setup`)

`dart run bin/peek.dart` printed:

```
200
Essence Mascara Lash Princess
_Map<String, dynamic>
```

So `dimensions` decodes to a `Map`, which means it is a nested JSON object.

### In `product.json`, find a number, a list of strings, a nested object and a list of objects

Each kind, taken from `test/fixtures/product.json`:

| Kind | Field | Value in the fixture |
|---|---|---|
| Number | `price` (also `rating`, `stock`, `weight`, `discountPercentage`) | `9.99`. `weight` is `4`, which has no decimal point, so Dart decodes it as an `int` |
| List of strings | `tags` (also `images`) | `["beauty", "mascara"]` |
| Nested object | `dimensions` (also `meta`) | `{"width": 15.14, "height": 13.08, "depth": 22.99}` |
| List of objects | `reviews` | 3 objects, each with `rating`, `comment`, `date`, `reviewerName` and `reviewerEmail` |

### Change the address to `/products/0`. What status code and body come back?

DummyJSON answers **404 Not Found** with a small JSON body:

```
{"message":"Product with id '0' not found"}
```

So an error response still has a JSON body. Product ids start at 1. That is why `_get` in Part 3 checks the status code before it decodes anything. Otherwise this `message` map would be passed to `Product.fromJson` as if it were a product.

---

## Part 2: Models from JSON (tag `p2-models`)

All four models are typed by hand in `lib/models/`: `Dimensions` and `Product` in `product.dart`, `Review` in `review.dart`, and `ProductPage` in `product_page.dart`. No converter website and no code generator was used.

How each kind of JSON value is handled:

- **Numbers** (`price`, `rating`, `width`, …) go through `(json['x'] as num).toDouble()`, because JSON `10` decodes as an `int` and `9.99` as a `double`. Review `rating` uses `.toInt()`.
- **Nullable field**: `brand` is `String?`, cast with `as String?`.
- **List of strings**: `tags` and `images` use `(json['tags'] as List?)?.cast<String>() ?? const []`.
- **List of objects**: `reviews` uses `.map((e) => Review.fromJson(e as Map<String, dynamic>)).toList()`. `ProductPage.products` reuses `Product.fromJson` the same way.
- **Nested object**: `dimensions` goes through `Dimensions.fromJson(...)`. `Review.date` goes through `DateTime.parse`.

### T6 decision: what happens when `tags` is missing

A product **without the `tags` key gets an empty list** (`const []`). It does not crash, and the field is not made nullable. "No tags" and "empty tags" mean the same thing to the UI, so a non-nullable `List<String>` avoids a `?.` check in every widget. `reviews` and `images` follow the same rule. A missing `brand` becomes `null`, because "no brand" is real information and the UI hides the brand line in that case. The second test in `test/models_test.dart` checks both rules.

### What exactly happens with `json['price'] as double` when the server sends `10`?

`jsonDecode` turns `10` (no decimal point) into an **`int`**. In Dart an `int` is not a `double`, so the cast fails with:

```
_TypeError: type 'int' is not a subtype of type 'double' in type cast
```

(This was checked with a small `dart run` script.) The error appears **at run time, not at compile time**. `json['price']` has the static type `dynamic`, so the compiler accepts any cast. The cast is only checked once real data arrives. A product priced `9.99` works, and a product priced `10` crashes, so the bug only shows up for some records. The fix is `(json['price'] as num).toDouble()`. On Flutter web the cast would *not* throw, because JavaScript has a single number type. That is one more reason to write the code that is correct on every platform.

### Why is it better to test `fromJson` with a saved file than with a live request?

- **Deterministic.** The file never changes. A live product can change its price or reviews at any time and break the assertions with no code change.
- **No network.** The test runs offline, on CI, in airplane mode and behind proxies. A test that fails because Wi-Fi dropped proves nothing about the parser.
- **Fast.** It reads a local file in milliseconds instead of waiting on an HTTP round trip.
- **Isolated.** A failure means the *parser* is wrong. With a live request it could be the server, DNS, a timeout or a rate limit.
- **Real data anyway.** The fixture is an exact copy of a real response, so the test still checks the parser against what the server truly sends, with no guessing.

---

## Part 3: The API service (tag `p3-api`)

`lib/data/product_api.dart` is the only file that knows the host, the paths and the error cases. It is also the only file that calls `jsonDecode`.

| Method | Request |
|---|---|
| `getProducts({limit = 20, skip = 0})` | `GET https://dummyjson.com/products?limit=20&skip=0` |
| `getProduct(id)` | `GET https://dummyjson.com/products/{id}` |
| `search(query)` | `GET https://dummyjson.com/products/search?q=…` |

### T8: how each failure becomes an `ApiException`

| Failure | Where it is caught | Message the user sees |
|---|---|---|
| No answer within 10 s | `.timeout(...)`, then `on TimeoutException` | "The server took too long to answer. Check your connection and try again." |
| No network, DNS failure or dropped socket | `on http.ClientException` | "No internet connection. Check your network and try again." |
| Status other than 200 | `statusCode != 200`, checked **before** the body is read | "Nothing was found here (error 404).", "The server is having trouble right now (error 5xx)…" and so on |
| Body that is not JSON (an HTML error page, for example) | `on FormatException` around `jsonDecode` | "The server sent a reply the app could not read." |
| Valid JSON in the wrong shape (missing key, wrong type) | `on TypeError` in `_parse` around `fromJson` | "The server sent data in a shape the app does not expect." |

`test/api_test.dart` covers all of these with `MockClient`. The two tests the handout requires are the fixture-in-a-page test and the 404 test. The extra tests cover the search query, the ClientException, the timeout (using a 50 ms timeout), bad JSON and a wrong shape. None of them uses the internet.

---

## Part 4: A Cubit for the list (tag `p4-cubit`)

- `lib/cubit/products_state.dart` holds the sealed `ProductsState` from the handout: `ProductsLoading`, `ProductsError(message)` and `ProductsLoaded(products, total)` with `hasMore`. `ProductsLoaded` also carries `isLoadingMore`, which drives the spinner in the button, and `loadMoreError`.
- `ProductsCubit` has three methods. `load()` shows a full-screen spinner and is also what Retry calls. `refresh()` is for pull-to-refresh: it reloads the first page while the old list stays visible. `loadMore()` is T11.
- **T11, no double request.** `loadMore()` returns at once if a page is already on its way (`_loadingMore` guard), and the button is disabled while `isLoadingMore` is true. The test *"a second tap while a page is loading sends no second request"* counts requests and checks that the second call sent nothing. A refresh bumps a `_generation` counter, so an old load-more page can never be glued onto a fresh list.
- **T12.** `DetailsCubit` has its own sealed states (`DetailsLoading`, `DetailsError` and `DetailsLoaded`) and loads `getProduct(id)`. The details screen shows swipeable images, brand, price, stars, tags, description, the three dimensions, and every review with its stars, name and date.
- **Wiring** (`main.dart`). `RepositoryProvider(create: (_) => ProductApi())` wraps `MaterialApp`. The list gets `BlocProvider(create: (c) => ProductsCubit(c.read<ProductApi>())..load())`. Every details route creates its own `DetailsCubit`, and BlocProvider closes it when the user goes back.

### `?delay=3000` and leaving the screen: what would happen without the `isClosed` check?

When the user presses back during the 3-second wait, `BlocProvider` calls `close()` on the Cubit, but the `await _api.getProducts()` is still pending. When the answer arrives, the code continues and calls `emit(...)` on a closed Cubit. Bloc then throws:

```
Bad state: Cannot emit new states after calling close
```

I checked this by temporarily removing the guard and running the test *"leaving the screen mid-request (close) does not throw: isClosed guard"*. The test then failed with exactly that line, and it passes with the guard. In the app the exception surfaces as an uncaught async error: red output in the debug console, and the `catch` around the request does not catch it because it is a `StateError`, not an `ApiException`. Nothing on screen changes, since the screen is already gone, but the app logs a crash and the work was wasted. `if (isClosed) return;` drops the late result quietly.

### Why does the test use `isA<…>()` instead of `ProductsLoaded([...])`? What would you add to compare by value?

`blocTest` compares the emitted states with `==`. The state classes do not override `==`, so Dart uses **identity**: `ProductsLoaded([p], total: 1) == ProductsLoaded([p], total: 1)` is `false` because they are two different objects. A `List` also compares by identity. `isA<ProductsLoaded>()` only checks the *type*, so it passes. `.having(...)` can then check individual fields, as the tests do with the message, the length and `isLoadingMore`.

To compare by value, give the states value equality. One way is to extend `Equatable` from the `equatable` package and list the fields in `props`, for example `List<Object?> get props => [products, total, isLoadingMore, loadMoreError];`, and do the same in `Product`, `Review` and `Dimensions`. The other way is to override `operator ==` and `hashCode` by hand, using `listEquals` for the list. Then `expect: () => [const ProductsLoading(), ProductsLoaded([product], total: 194)]` would work. Value equality also lets Bloc skip emitting a state that equals the current one.

---

## Part 5: A Bloc for search (tag `p5-bloc`)

- `lib/bloc/search_event.dart` has two events: `SearchSubmitted(query)` and `SearchCleared`.
- `lib/bloc/search_state.dart` has five states: `SearchIdle`, `SearchLoading`, `SearchResults(products)`, `SearchEmpty(query)` and `SearchError(message)`.
- `lib/bloc/search_bloc.dart` is the handout's Bloc, with `on<SearchSubmitted>(…, transformer: restartable())`.
- `lib/screens/search_screen.dart` has a `TextField` in the app bar, which adds `SearchSubmitted` on submit, and a clear (×) button, which adds `SearchCleared`. There is one designed view per state:

| State | What the screen shows |
|---|---|
| `SearchIdle` | Search icon and the hint "Type a word like phone, laptop or lipstick" |
| `SearchLoading` | Spinner |
| `SearchResults` | "N results", then the list, reusing `ProductTile`; tapping a row opens details |
| `SearchEmpty` | "No products match "query"" and a tip. This is **not** styled as an error |
| `SearchError` | Cloud-off icon, the `ApiException` message and a **Retry** button |

### T15: proving the cancel. What I saw

DummyJSON's `delay` must **not** stay in the shipped search path, so `ProductApi` has a `searchDelayMs` hook that is `0` by default. It adds `&delay=3000` only when the app is started with:

```
flutter run --dart-define=SEARCH_DELAY_MS=3000
```

I ran the same experiment against the **real** API with `tool/t15_live_cancel_test.dart` (`flutter test tool/t15_live_cancel_test.dart --reporter expanded`). It sets `delay=3000`, searches **phone**, and 300 ms later searches **laptop**. Output, unedited:

```
--- restartable() (the app) ---
1 ms  -> add SearchSubmitted(phone)
16 ms  SearchLoading
303 ms  -> add SearchSubmitted(laptop)
3522 ms  SearchResults(5: Apple MacBook Pro 14 Inch Space Grey, Asus Zenbook Pro Dual Screen Laptop, …)
--- concurrent() (Bloc default) ---
0 ms  -> add SearchSubmitted(phone)
1 ms  SearchLoading
300 ms  -> add SearchSubmitted(laptop)
3066 ms  SearchResults(23: Apple AirPods Max Silver, Apple iPhone Charger, …)
3451 ms  SearchResults(5: Apple MacBook Pro 14 Inch Space Grey, Asus Zenbook Pro Dual Screen Laptop, …)
```

**Observation.** With `restartable()`, the spinner stayed up and then **only the 5 laptop results appeared**. The 23 phone results arrived from the server at about 3.0 s, but the phone handler had already been cancelled, so its late `emit` was dropped. With Bloc's default (concurrent) transformer, the 23 **phone results flashed on screen for about 0.4 s** before the laptop results replaced them. If the phone answer had been *slower* than the laptop one, the wrong (phone) results would have stayed on screen.

The same comparison runs offline in `test/search_bloc_test.dart` (group *"T15: a new search cancels the old one"*), with a `MockClient` that waits 300 ms instead of the real `delay`.

---

## Checkpoint questions

### 1. Trace one product from the HTTP response to a row on screen

| # | Type | What happens | File |
|---|---|---|---|
| 1 | `Uri` | `Uri.https('dummyjson.com', '/products', {'limit': '20', 'skip': '0'})` | `lib/data/product_api.dart` (`getProducts`) |
| 2 | `http.Response` | `_client.get(uri).timeout(10 s)`. The status code is checked: anything other than 200 becomes an `ApiException` | `lib/data/product_api.dart` (`_get`) |
| 3 | `String` | `response.body`, the raw JSON text | `lib/data/product_api.dart` (`_get`) |
| 4 | `Map<String, dynamic>` | `jsonDecode(response.body) as Map<String, dynamic>`. This is the only `jsonDecode` in the app | `lib/data/product_api.dart` (`_get`) |
| 5 | `ProductPage` → `List<Product>` (each with `Dimensions` and `List<Review>`) | `ProductPage.fromJson` maps every element through `Product.fromJson`, which calls `Dimensions.fromJson` and `Review.fromJson` | `lib/models/product_page.dart`, `lib/models/product.dart`, `lib/models/review.dart` |
| 6 | `ProductsLoaded` (a `ProductsState`) | The Cubit awaits the page and calls `emit(ProductsLoaded(page.products, total: page.total))` | `lib/cubit/products_cubit.dart`, `lib/cubit/products_state.dart` |
| 7 | Widget tree | `BlocBuilder<ProductsCubit, ProductsState>` switches on the state. `ProductsLoaded` builds a `ListView` whose rows are `ProductTile(products[i])`. Each row shows `Image.network(thumbnail)`, the title, and `$9.99 · ★ 2.6` | `lib/screens/products_screen.dart`, `lib/widgets/product_tile.dart` |

### 2. Which errors can `getProducts` meet, and which state does the user see for each?

Every error ends as an `ApiException`. The Cubit turns it into `ProductsError(message)`. The screen shows it as a cloud-off icon, *"Could not load products"*, the message and a **Retry** button. If the error happens during **Load more**, the list stays and the message appears above the button (`ProductsLoaded.loadMoreError`).

| Error | Where | Message in `ProductsError` |
|---|---|---|
| No network, DNS failure, dropped connection (`http.ClientException`) | `_get` | "No internet connection. Check your network and try again." |
| No answer within 10 s (`TimeoutException`) | `_get` | "The server took too long to answer. Check your connection and try again." |
| HTTP 404 | `_get` | "Nothing was found here (error 404)." |
| HTTP 429 | `_get` | "Too many requests. Wait a moment and try again (error 429)." |
| HTTP 5xx | `_get` | "The server is having trouble right now (error 5xx). Try again later." |
| Any other non-200 | `_get` | "The server answered with an unexpected status (error N)." |
| Body is not JSON (`FormatException`), or the JSON is not an object | `_get` | "The server sent a reply the app could not read." |
| JSON with a wrong or missing field (`TypeError` or `FormatException` inside `fromJson`) | `_parse` | "The server sent data in a shape the app does not expect." |

A successful page with zero products is not an error. On the list it shows "All 0 products shown", and in search it is `SearchEmpty`.

### 3. When would you choose a Cubit and when a Bloc?

- **Cubit** fits when the UI calls a few plain methods and each call simply leads to new states. The list is like that: `load()`, `refresh()` and `loadMore()` are called from buttons. There is no stream of user input to manage, and the one concurrency rule ("no second Load more while one is running") is a simple `bool` guard. A Cubit has less code: no event classes and no `on<…>` registration.
- **Bloc** fits when the input is a *stream of events* and you need control over *how* those events are processed over time, such as cancelling, debouncing or queueing. Search is like that: the user can submit `phone` and then `laptop` before the first answer arrives. With a Bloc this is one line, `transformer: restartable()`, and the old search is cancelled. Events are also explicit classes, so they show up in `onTransition` logs and are easy to replay in tests.

Rule of thumb: start with a Cubit, and switch to a Bloc when you need event transformers (restartable, debounce, droppable, sequential) or an event log.

### 4. What does `restartable()` do, and what would the user see with the default transformer instead?

`restartable()` (from `bloc_concurrency`) processes **only the latest** `SearchSubmitted`. When a new event arrives while the previous handler is still waiting on `await _api.search(...)`, the previous handler is **cancelled**. Its subscription is dropped, so any `emit` it makes later is ignored. Old results can never overwrite new ones.

Bloc's **default** transformer is *concurrent*. Every event's handler runs to the end in parallel. In the live T15 run, the user typed "laptop" but first saw the **23 phone results flash** for about 0.4 s, and only then the 5 laptop results. Worse, if the phone request is *slower* than the laptop request (a network race), the phone results arrive *last* and **stay on screen** under a search box that says "laptop".

### 5. Why must widgets never call `http.get` or read a `Map` directly? Give two reasons.

1. **Testability and separation.** If the network and the parsing live in `ProductApi` and the models, they can be tested without a device, using `MockClient` and a fixture, and the Cubit or Bloc can be tested without widgets. A widget that calls `http.get` can only be tested with a real network and a real screen. It also mixes three jobs (fetching, parsing, drawing) in one `build` method.
2. **Type safety and one place for errors.** A `Map<String, dynamic>` has no types: `json['prise']`, a typo, compiles fine and crashes at run time, scattered across every widget that reads it. A `Product` is checked by the compiler, and parsing errors are caught in one place (`fromJson` and `_parse`), where they become an `ApiException` and then a designed error state. Widgets that read maps would each need their own `try/catch`, and they would show red error screens.
3. **`build` can run many times.** Flutter calls `build` on every rebuild, for example after a theme change, a keyboard animation or a parent `setState`. A widget that calls `http.get` inside `build` would send the request again and again. Keeping the request in a Cubit means one request, one state, and many cheap redraws. It also lets the `isClosed` guard handle a user who leaves mid-request.

---

## Stretch goals

Two stretch goals were done: **1 (Categories)** and **2 (Offline copy)**. Stretch 3 (POST) and Stretch 4 (code generation) were not attempted. The hand-written models are the only models in the project.

### Stretch 1: Categories

- `ProductApi.getCategories()` reads `/products/category-list`. That endpoint answers with a **bare JSON list** (`["beauty", "fragrances", …]`), not an object. So `_get` was split: `_getJson` sends the request and decodes, which is still the only `jsonDecode` of a response, and `_get` additionally requires a JSON object. `getProducts(category: 'laptops')` pages `/products/category/laptops` with the same `limit` and `skip`.
- `CategoriesCubit` (its own sealed states `CategoriesLoading`, `CategoriesError` and `CategoriesLoaded(categories, selected)`) feeds the chip row above the list. Tapping a chip calls `CategoriesCubit.select(slug)` and `ProductsCubit.showCategory(slug)`, so Load more, pull-to-refresh, Retry and the offline copy work inside a category too. Slugs are shown as labels (`home-decoration` becomes "Home Decoration").

### Stretch 2: Offline copy

- `toJson()` is written **by hand** on `Product`, `Dimensions`, `Review` and `ProductPage`, as the mirror of `fromJson`. A round-trip test checks that `fromJson(toJson(p))` gives the same values.
- `lib/data/product_cache.dart` defines `PrefsProductCache`, which saves the last successful first page per category (`all`, `beauty`, …) as JSON in `shared_preferences` (`SharedPreferencesAsync`), together with the time it was saved. It belongs to the data layer, like `ProductApi`, so no Cubit or widget sees JSON.
- When the first page fails with an `ApiException` and a saved copy exists, the Cubit emits `ProductsLoaded(..., offlineSince, offlineReason)` instead of `ProductsError`. The screen then shows a banner, *"Offline: saved copy from Nov 24, 14:03"*, with the reason and a **Retry** button above the saved rows. **Load more** is hidden, because nothing more can be paged in offline. Without a saved copy, the normal error screen with Retry appears.
