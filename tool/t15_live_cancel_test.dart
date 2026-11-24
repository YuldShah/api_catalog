// T15 "Prove the cancel", against the REAL DummyJSON with delay=3000.
//
// This file is NOT in test/, so `flutter test` (the offline suite) never runs
// it. Run it on purpose, with internet:
//
//   flutter test tool/t15_live_cancel_test.dart --reporter expanded
//
// It searches "phone" and, 300 ms later, "laptop". Each request waits 3 s on
// the server. It prints every state the Bloc emits, with a timestamp, once
// with restartable() (what the app uses) and once with the default
// concurrent transformer (for comparison).
// ignore_for_file: avoid_print
library;

import 'package:api_catalog/bloc/search_bloc.dart';
import 'package:api_catalog/data/product_api.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_test/flutter_test.dart';

Future<List<String>> run(String label, SearchBloc bloc) async {
  final log = <String>[];
  final clock = Stopwatch()..start();
  String describe(SearchState s) => switch (s) {
        SearchIdle() => 'SearchIdle',
        SearchLoading() => 'SearchLoading',
        SearchResults(:final products) =>
          'SearchResults(${products.length}: ${products.take(2).map((p) => p.title).join(', ')}, …)',
        SearchEmpty(:final query) => 'SearchEmpty($query)',
        SearchError(:final message) => 'SearchError($message)',
      };
  final sub = bloc.stream.listen((s) => log.add('${clock.elapsedMilliseconds} ms  ${describe(s)}'));

  bloc.add(const SearchSubmitted('phone'));
  log.add('${clock.elapsedMilliseconds} ms  -> add SearchSubmitted(phone)');
  await Future<void>.delayed(const Duration(milliseconds: 300));
  bloc.add(const SearchSubmitted('laptop'));
  log.add('${clock.elapsedMilliseconds} ms  -> add SearchSubmitted(laptop)');
  await Future<void>.delayed(const Duration(seconds: 6));

  await sub.cancel();
  await bloc.close();
  print('--- $label ---');
  log.forEach(print);
  return log;
}

void main() {
  test('live: restartable vs concurrent with delay=3000', () async {
    final api = ProductApi(searchDelayMs: 3000);

    final restart = await run('restartable() (the app)', SearchBloc(api));
    final results = restart.where((l) => l.contains('SearchResults')).toList();
    expect(results, hasLength(1));
    expect(results.single, contains('MacBook')); // laptop results only

    final conc = await run('concurrent() (Bloc default)', SearchBloc(api, submitTransformer: concurrent()));
    expect(conc.where((l) => l.contains('SearchResults')), hasLength(2));

    api.close();
  }, timeout: const Timeout(Duration(seconds: 40)));
}
