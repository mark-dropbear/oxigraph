import 'package:file/local.dart';
import 'package:file/memory.dart';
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

    test('on-disk persistence holds data across store instances with LocalFileSystem', () {
      final fs = const LocalFileSystem();
      final tempDir = fs.systemTempDirectory.createTempSync('oxigraph_test_');
      try {
        // Open store using LocalFileSystem Directory object, write, and close
        final writeStore = Store(tempDir);
        writeStore.insert(
          'http://example.com/s',
          'http://example.com/p',
          'http://example.com/o',
        );
        expect(writeStore.length, 1);
        writeStore.close();

        // Re-open store from same Directory object
        final readStore = Store(tempDir);
        expect(readStore.length, 1);
        expect(
          readStore.contains(
            'http://example.com/s',
            'http://example.com/p',
            'http://example.com/o',
          ),
          isTrue,
        );
        readStore.close();
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('Store falls back to in-memory when using MemoryFileSystem', () {
      final fs = MemoryFileSystem();
      final tempDir = fs.directory('/virtual/db');

      // Since it's MemoryFileSystem, this resolves to an in-memory Store under the hood.
      final store1 = Store(tempDir);
      store1.insert(
        'http://example.com/s',
        'http://example.com/p',
        'http://example.com/o',
      );
      expect(store1.length, 1);
      expect(
        store1.contains(
          'http://example.com/s',
          'http://example.com/p',
          'http://example.com/o',
        ),
        isTrue,
      );
      store1.close();
    });
  });
}
