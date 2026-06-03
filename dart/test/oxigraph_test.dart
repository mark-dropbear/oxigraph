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

    test('SPARQL SELECT query retrieves solutions', () {
      store.insert('http://example.com/s1', 'http://example.com/p1', 'http://example.com/o1');
      store.insert('http://example.com/s2', 'http://example.com/p2', 'http://example.com/o2');

      final qResult = store.query('SELECT ?s WHERE { ?s <http://example.com/p1> ?o }');
      expect(qResult['type'], 'solutions');
      expect(qResult['result'], contains('http://example.com/s1'));
      expect(qResult['result'], isNot(contains('http://example.com/s2')));
    });

    test('SPARQL ASK query returns boolean', () {
      store.insert('http://example.com/s1', 'http://example.com/p1', 'http://example.com/o1');

      final askTrue = store.query('ASK { ?s <http://example.com/p1> ?o }');
      expect(askTrue['type'], 'boolean');
      expect(askTrue['result'], contains('"boolean":true'));

      final askFalse = store.query('ASK { ?s <http://example.com/p2> ?o }');
      expect(askFalse['type'], 'boolean');
      expect(askFalse['result'], contains('"boolean":false'));
    });

    test('SPARQL CONSTRUCT query returns graph', () {
      store.insert('http://example.com/s1', 'http://example.com/p1', 'http://example.com/o1');

      final constructResult = store.query('CONSTRUCT WHERE { ?s ?p ?o }');
      expect(constructResult['type'], 'graph');
      expect(constructResult['result'], contains('<http://example.com/s1>'));
    });

    test('SPARQL query syntax error throws StateError', () {
      expect(
        () => store.query('INVALID QUERY'),
        throwsStateError,
      );
    });

    test('SPARQL UPDATE inserts and deletes data', () {
      expect(store.length, 0);

      // Perform SPARQL Update to insert a triple
      store.update(
        'INSERT DATA { <http://example.com/s1> <http://example.com/p1> <http://example.com/o1> }',
      );
      expect(store.length, 1);
      expect(
        store.contains('http://example.com/s1', 'http://example.com/p1', 'http://example.com/o1'),
        isTrue,
      );

      // Perform SPARQL Update to delete a triple
      store.update(
        'DELETE WHERE { <http://example.com/s1> ?p ?o }',
      );
      expect(store.length, 0);
    });

    test('SPARQL update syntax error throws StateError', () {
      expect(
        () => store.update('INVALID UPDATE'),
        throwsStateError,
      );
    });
  });
}
