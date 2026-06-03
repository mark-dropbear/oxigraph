import 'package:oxigraph/oxigraph.dart';
import 'package:test/test.dart';

void main() {
  group('Oxigraph Store Tests', () {
    late Store store;

    setUp(() {
      store = Store();
    });

    tearDown(() {
      store.close();
    });

    test('initial store is empty', () {
      expect(store.length, 0);
    });

    test('insert and contains triple', () {
      const s = 'http://example.com/s';
      const p = 'http://example.com/p';
      const o = 'http://example.com/o';

      expect(store.contains(s, p, o), isFalse);

      store.insert(s, p, o);
      expect(store.length, 1);
      expect(store.contains(s, p, o), isTrue);
    });

    test('insert with literal object', () {
      const s = 'http://example.com/s';
      const p = 'http://example.com/p';
      const oLiteral = 'Hello World from Dart!';

      store.insert(s, p, oLiteral);
      expect(store.length, 1);
      expect(store.contains(s, p, oLiteral), isTrue);
    });

    test('insert, contain, and delete triple', () {
      const s = 'http://example.com/s';
      const p = 'http://example.com/p';
      const o = 'http://example.com/o';

      store.insert(s, p, o);
      expect(store.length, 1);
      expect(store.contains(s, p, o), isTrue);

      store.remove(s, p, o);
      expect(store.length, 0);
      expect(store.contains(s, p, o), isFalse);
    });

    test('reject invalid URI for subject/predicate', () {
      expect(
        () => store.insert('invalid-uri', 'http://example.com/p', 'http://example.com/o'),
        throwsArgumentError,
      );
    });
  });
}
