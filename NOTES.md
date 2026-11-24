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
