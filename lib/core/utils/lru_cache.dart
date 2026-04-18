import 'dart:collection';

/// Fixed-capacity LRU cache.
///
/// Insertion order tracks recency: the least-recently-used entry lives at the
/// head of the underlying [LinkedHashMap]. [get] promotes the accessed entry
/// to the tail. When [put] pushes size past [capacity], the oldest entries
/// are evicted and [onEvict] (if provided) is notified for each.
///
/// Does not support null values — [get] uses null to signal a miss.
class LruCache<K, V extends Object> {
  LruCache({required this.capacity, this.onEvict}) : assert(capacity >= 0);

  final int capacity;
  final void Function(K key, V value)? onEvict;

  final LinkedHashMap<K, V> _entries = LinkedHashMap<K, V>();

  int get length => _entries.length;

  bool containsKey(K key) => _entries.containsKey(key);

  V? get(K key) {
    final value = _entries.remove(key);
    if (value == null) return null;
    _entries[key] = value;
    return value;
  }

  void put(K key, V value) {
    _entries.remove(key);
    _entries[key] = value;
    while (_entries.length > capacity) {
      final oldestKey = _entries.keys.first;
      final oldestValue = _entries.remove(oldestKey) as V;
      onEvict?.call(oldestKey, oldestValue);
    }
  }

  void clear() {
    if (_entries.isEmpty) return;
    final callback = onEvict;
    if (callback == null) {
      _entries.clear();
      return;
    }
    final snapshot = List<MapEntry<K, V>>.from(_entries.entries);
    _entries.clear();
    for (final entry in snapshot) {
      callback(entry.key, entry.value);
    }
  }
}
