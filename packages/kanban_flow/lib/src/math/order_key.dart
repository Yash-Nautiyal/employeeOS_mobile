/// Fractional order keys: strings whose lexicographic order is the item
/// order. Moving an item writes one new key, so persisting a move updates a
/// single row instead of renumbering the whole list.
///
/// A key is an integer part followed by a base-62 fraction:
///  * The head character encodes the integer part's length: 'a'..'z' are
///    non-negative integers with 1..26 digits, 'Z'..'A' negative ones.
///    Appending or prepending only increments or decrements the integer,
///    so keys grow logarithmically (1000 appends stay ~3 characters).
///  * The fraction never ends in '0', so a key always exists between any
///    two distinct keys.
///
/// Algorithm after David Greenspan, "Implementing Fractional Indexing".
abstract final class KanbanOrderKey {
  static const String digits =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
  static final String _smallestInteger = 'A${'0' * 26}';

  /// A key strictly between [before] and [after]. Null means open-ended.
  /// Throws [ArgumentError] for invalid keys or if before ≥ after.
  static String between(String? before, String? after) {
    if (before != null) _validate(before);
    if (after != null) _validate(after);
    if (before != null && after != null && before.compareTo(after) >= 0) {
      throw ArgumentError('$before must sort before $after');
    }
    if (before == null) {
      if (after == null) return 'a0';
      final ib = _integerPart(after);
      final fb = after.substring(ib.length);
      if (ib == _smallestInteger) return ib + _midpoint('', fb);
      if (ib.compareTo(after) < 0) return ib;
      final res = _decrement(ib);
      if (res == null) throw StateError('Cannot order before $after');
      return res;
    }
    final ia = _integerPart(before);
    final fa = before.substring(ia.length);
    if (after == null) {
      return _increment(ia) ?? ia + _midpoint(fa, null);
    }
    final ib = _integerPart(after);
    final fb = after.substring(ib.length);
    if (ia == ib) return ia + _midpoint(fa, fb);
    final i = _increment(ia);
    if (i == null) throw StateError('Cannot order after $before');
    if (i.compareTo(after) < 0) return i;
    return ia + _midpoint(fa, null);
  }

  /// [count] ascending keys, for seeding an existing list.
  static List<String> spread(int count) {
    final keys = <String>[];
    String? prev;
    for (var i = 0; i < count; i++) {
      prev = between(prev, null);
      keys.add(prev);
    }
    return keys;
  }

  static int _integerLength(String head) {
    final c = head.codeUnitAt(0);
    if (c >= 0x61 && c <= 0x7A) return c - 0x61 + 2; // 'a'..'z'
    if (c >= 0x41 && c <= 0x5A) return 0x5A - c + 2; // 'Z'..'A'
    throw ArgumentError('Invalid order key head: $head');
  }

  static String _integerPart(String key) {
    final len = _integerLength(key[0]);
    if (len > key.length) throw ArgumentError('Invalid order key: $key');
    return key.substring(0, len);
  }

  static void _validate(String key) {
    if (key.isEmpty) throw ArgumentError('Empty order key');
    if (key == _smallestInteger) throw ArgumentError('Invalid order key: $key');
    final i = _integerPart(key);
    if (key.substring(i.length).endsWith('0')) {
      throw ArgumentError('Order key fraction must not end in "0": $key');
    }
  }

  static String? _increment(String x) {
    final head = x[0];
    final digs = x.substring(1).split('');
    var carry = true;
    for (var i = digs.length - 1; carry && i >= 0; i--) {
      final d = digits.indexOf(digs[i]) + 1;
      if (d == digits.length) {
        digs[i] = '0';
      } else {
        digs[i] = digits[d];
        carry = false;
      }
    }
    if (!carry) return head + digs.join();
    if (head == 'Z') return 'a0';
    if (head == 'z') return null;
    final h = String.fromCharCode(head.codeUnitAt(0) + 1);
    if (h.compareTo('a') > 0) {
      digs.add('0');
    } else {
      digs.removeLast();
    }
    return h + digs.join();
  }

  static String? _decrement(String x) {
    final head = x[0];
    final digs = x.substring(1).split('');
    var borrow = true;
    for (var i = digs.length - 1; borrow && i >= 0; i--) {
      final d = digits.indexOf(digs[i]) - 1;
      if (d == -1) {
        digs[i] = digits[digits.length - 1];
      } else {
        digs[i] = digits[d];
        borrow = false;
      }
    }
    if (!borrow) return head + digs.join();
    if (head == 'a') return 'Z${digits[digits.length - 1]}';
    if (head == 'A') return null;
    final h = String.fromCharCode(head.codeUnitAt(0) - 1);
    if (h.compareTo('Z') < 0) {
      digs.add(digits[digits.length - 1]);
    } else {
      digs.removeLast();
    }
    return h + digs.join();
  }

  /// A fraction strictly between fractions [a] and [b] (b null = 1).
  static String _midpoint(String a, String? b) {
    if (b != null) {
      // Skip the shared prefix (a is padded with zeros on the right).
      var n = 0;
      while (n < b.length && (n < a.length ? a[n] : '0') == b[n]) {
        n++;
      }
      if (n > 0) {
        return b.substring(0, n) +
            _midpoint(n < a.length ? a.substring(n) : '', b.substring(n));
      }
    }
    final digitA = a.isEmpty ? 0 : digits.indexOf(a[0]);
    final digitB = b == null ? digits.length : digits.indexOf(b[0]);
    if (digitB - digitA > 1) {
      return digits[((digitA + digitB) / 2).round()];
    }
    // Adjacent first digits: b's first digit alone fits if b is longer.
    if (b != null && b.length > 1) return b.substring(0, 1);
    return digits[digitA] + _midpoint(a.length > 1 ? a.substring(1) : '', null);
  }
}
