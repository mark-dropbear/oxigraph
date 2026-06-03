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

    test('Read-only on-disk store works as expected', () {
      final fs = const LocalFileSystem();
      final tempDir = fs.systemTempDirectory.createTempSync('oxigraph_readonly_test_');
      try {
        // 1. Create a store, write data, and close it
        final initStore = Store(tempDir);
        initStore.insert(
          'http://example.com/s',
          'http://example.com/p',
          'http://example.com/o',
        );
        expect(initStore.length, 1);
        initStore.close();

        // 2. Open it in read-only mode
        final roStore = Store.readOnly(tempDir);
        expect(roStore.readOnly, isTrue);
        expect(roStore.length, 1);
        expect(
          roStore.contains(
            'http://example.com/s',
            'http://example.com/p',
            'http://example.com/o',
          ),
          isTrue,
        );

        // 3. Verify that querying works
        final selectRes = roStore.query('SELECT ?s WHERE { ?s ?p ?o }');
        expect(selectRes['type'], 'solutions');
        expect(selectRes['result'], contains('http://example.com/s'));

        // 4. Verify that mutating throws StateError
        expect(
          () => roStore.insert('http://example.com/s2', 'http://example.com/p2', 'http://example.com/o2'),
          throwsStateError,
        );
        expect(
          () => roStore.remove('http://example.com/s', 'http://example.com/p', 'http://example.com/o'),
          throwsStateError,
        );
        expect(
          () => roStore.update('INSERT DATA { <http://example.com/s2> <http://example.com/p2> <http://example.com/o2> }'),
          throwsStateError,
        );

        roStore.close();
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('Read-only store constructor validation', () {
      // Trying to open read-only on virtual filesystem throws ArgumentError
      final memFs = MemoryFileSystem();
      final tempDir = memFs.directory('/db');
      expect(
        () => Store.readOnly(tempDir),
        throwsArgumentError,
      );
    });

    test('loadString and dump works with Turtle and N-Triples', () {
      const turtleData = '@prefix ex: <http://example.com/> .\n'
          'ex:s ex:p ex:o .';

      store.loadString(turtleData, format: RdfFormat.turtle, baseUri: 'http://example.com/');
      expect(store.length, 1);
      expect(
        store.contains('http://example.com/s', 'http://example.com/p', 'http://example.com/o'),
        isTrue,
      );

      final turtleDump = store.dump(format: RdfFormat.turtle);
      expect(turtleDump, contains('<http://example.com/s>'));

      final ntDump = store.dump(format: RdfFormat.nTriples);
      expect(
        ntDump.trim(),
        equals('<http://example.com/s> <http://example.com/p> <http://example.com/o> .'),
      );
    });

    test('loadFile loads data correctly from disk', () {
      final fs = const LocalFileSystem();
      final tempFile = fs.systemTempDirectory.createTempSync('oxigraph_file_test_').childFile('data.nt');
      try {
        tempFile.writeAsStringSync(
          '<http://example.com/s1> <http://example.com/p1> <http://example.com/o1> .\n'
          '<http://example.com/s2> <http://example.com/p2> <http://example.com/o2> .\n',
        );

        store.loadFile(tempFile.path, format: RdfFormat.nTriples);
        expect(store.length, 2);
        expect(
          store.contains('http://example.com/s1', 'http://example.com/p1', 'http://example.com/o1'),
          isTrue,
        );
        expect(
          store.contains('http://example.com/s2', 'http://example.com/p2', 'http://example.com/o2'),
          isTrue,
        );
      } finally {
        tempFile.parent.deleteSync(recursive: true);
      }
    });

    test('loading malformed RDF throws StateError', () {
      expect(
        () => store.loadString('INVALID RDF DATA', format: RdfFormat.turtle),
        throwsStateError,
      );

      expect(
        () => store.loadFile('/nonexistent/file/path.nt', format: RdfFormat.nTriples),
        throwsStateError,
      );
    });
  });
}
