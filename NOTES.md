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
