import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/utils/lru_cache.dart';

void main() {
  group('LruCache', () {
    test('get returns null for missing key', () {
      final cache = LruCache<String, int>(capacity: 3);
      expect(cache.get('missing'), isNull);
    });

    test('put then get returns the stored value', () {
      final cache = LruCache<String, int>(capacity: 3);
      cache.put('a', 1);
      expect(cache.get('a'), 1);
    });

    test('containsKey reflects membership without mutating recency', () {
      final cache = LruCache<String, int>(capacity: 2);
      cache.put('a', 1);
      cache.put('b', 2);
      expect(cache.containsKey('a'), isTrue);
      // 'a' should still be the oldest — inserting 'c' evicts it.
      cache.put('c', 3);
      expect(cache.containsKey('a'), isFalse);
    });

    test('exceeding capacity evicts least-recently-inserted entry', () {
      final evictedKeys = <String>[];
      final evictedValues = <int>[];
      final cache = LruCache<String, int>(
        capacity: 2,
        onEvict: (k, v) {
          evictedKeys.add(k);
          evictedValues.add(v);
        },
      );
      cache.put('a', 1);
      cache.put('b', 2);
      cache.put('c', 3);
      expect(cache.containsKey('a'), isFalse);
      expect(cache.get('b'), 2);
      expect(cache.get('c'), 3);
      expect(evictedKeys, ['a']);
      expect(evictedValues, [1]);
    });

    test('get marks an entry as most-recently-used', () {
      final evicted = <String>[];
      final cache = LruCache<String, int>(
        capacity: 2,
        onEvict: (k, _) => evicted.add(k),
      );
      cache.put('a', 1);
      cache.put('b', 2);
      cache.get('a'); // promote 'a'
      cache.put('c', 3); // should evict 'b', not 'a'
      expect(cache.containsKey('a'), isTrue);
      expect(cache.containsKey('b'), isFalse);
      expect(evicted, ['b']);
    });

    test('put for an existing key updates value without invoking onEvict', () {
      final evicted = <String>[];
      final cache = LruCache<String, int>(
        capacity: 2,
        onEvict: (k, _) => evicted.add(k),
      );
      cache.put('a', 1);
      cache.put('a', 99);
      expect(cache.get('a'), 99);
      expect(cache.length, 1);
      expect(evicted, isEmpty);
    });

    test('re-putting a key promotes it to most-recent', () {
      final cache = LruCache<String, int>(capacity: 2);
      cache.put('a', 1);
      cache.put('b', 2);
      cache.put('a', 1); // promote 'a'
      cache.put('c', 3); // evicts 'b'
      expect(cache.containsKey('a'), isTrue);
      expect(cache.containsKey('b'), isFalse);
      expect(cache.containsKey('c'), isTrue);
    });

    test('clear empties the cache and notifies onEvict for each entry', () {
      final evicted = <String>[];
      final cache = LruCache<String, int>(
        capacity: 4,
        onEvict: (k, _) => evicted.add(k),
      );
      cache.put('a', 1);
      cache.put('b', 2);
      cache.clear();
      expect(cache.length, 0);
      expect(evicted, containsAll(<String>['a', 'b']));
    });

    test('capacity of zero evicts immediately on put', () {
      final evicted = <String>[];
      final cache = LruCache<String, int>(
        capacity: 0,
        onEvict: (k, _) => evicted.add(k),
      );
      cache.put('a', 1);
      expect(cache.length, 0);
      expect(evicted, ['a']);
    });
  });
}
