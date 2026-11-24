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
