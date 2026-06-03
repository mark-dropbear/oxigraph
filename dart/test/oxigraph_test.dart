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

    test('insert and contains triple with NamedNode', () {
      final s = const NamedNode('http://example.com/s');
      final p = const NamedNode('http://example.com/p');
      final o = const NamedNode('http://example.com/o');

      expect(store.contains(s, p, o), isFalse);

      store.insert(s, p, o);
      expect(store.length, 1);
      expect(store.contains(s, p, o), isTrue);
    });

    test('insert with literal object (simple, language, and datatype)', () {
      final s = const NamedNode('http://example.com/s');
      final p = const NamedNode('http://example.com/p');
      final oSimple = const Literal('Hello World from Dart!');
      final oLang = const Literal('Bonjour', language: 'fr');
      final oTyped = const Literal('42',
          datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'));

      store.insert(s, p, oSimple);
      store.insert(s, p, oLang);
      store.insert(s, p, oTyped);

      expect(store.length, 3);
      expect(store.contains(s, p, oSimple), isTrue);
      expect(store.contains(s, p, oLang), isTrue);
      expect(store.contains(s, p, oTyped), isTrue);
    });

    test('insert, contain, and delete triple', () {
      final s = const NamedNode('http://example.com/s');
      final p = const NamedNode('http://example.com/p');
      final o = const NamedNode('http://example.com/o');

      store.insert(s, p, o);
      expect(store.length, 1);
      expect(store.contains(s, p, o), isTrue);

      store.remove(s, p, o);
      expect(store.length, 0);
      expect(store.contains(s, p, o), isFalse);
    });

    test('reject invalid URI for subject/predicate', () {
      expect(
        () => store.insert(
          const NamedNode('invalid-uri'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        ),
        throwsArgumentError,
      );
    });

    test('reject Literal as subject', () {
      expect(
        () => store.insert(
          const Literal('invalid-subject'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        ),
        throwsArgumentError,
      );
    });

    test('insert and contains in named graph', () {
      final s = const NamedNode('http://example.com/s');
      final p = const NamedNode('http://example.com/p');
      final o = const NamedNode('http://example.com/o');
      final g = const NamedGraph(NamedNode('http://example.com/g'));

      expect(store.contains(s, p, o, g), isFalse);
      store.insert(s, p, o, g);
      expect(store.length, 1);
      expect(store.contains(s, p, o, g), isTrue);
      // It should not be in the default graph
      expect(store.contains(s, p, o), isFalse);
    });

    test('quad wrappers add, delete, containsQuad', () {
      final q1 = const Quad(
        NamedNode('http://example.com/s'),
        NamedNode('http://example.com/p'),
        NamedNode('http://example.com/o'),
      );
      final q2 = const Quad(
        NamedNode('http://example.com/s'),
        NamedNode('http://example.com/p'),
        BlankNode('b1'),
        NamedGraph(NamedNode('http://example.com/g')),
      );

      expect(store.containsQuad(q1), isFalse);
      expect(store.containsQuad(q2), isFalse);

      store.add(q1);
      store.add(q2);
      expect(store.length, 2);
      expect(store.containsQuad(q1), isTrue);
      expect(store.containsQuad(q2), isTrue);

      store.delete(q1);
      expect(store.length, 1);
      expect(store.containsQuad(q1), isFalse);
      expect(store.containsQuad(q2), isTrue);
    });

    test('on-disk persistence holds data across store instances with LocalFileSystem', () {
      final fs = const LocalFileSystem();
      final tempDir = fs.systemTempDirectory.createTempSync('oxigraph_test_');
      try {
        final writeStore = Store(tempDir);
        writeStore.insert(
          const NamedNode('http://example.com/s'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        );
        expect(writeStore.length, 1);
        writeStore.close();

        final readStore = Store(tempDir);
        expect(readStore.length, 1);
        expect(
          readStore.contains(
            const NamedNode('http://example.com/s'),
            const NamedNode('http://example.com/p'),
            const NamedNode('http://example.com/o'),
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

      final store1 = Store(tempDir);
      store1.insert(
        const NamedNode('http://example.com/s'),
        const NamedNode('http://example.com/p'),
        const NamedNode('http://example.com/o'),
      );
      expect(store1.length, 1);
      expect(
        store1.contains(
          const NamedNode('http://example.com/s'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        ),
        isTrue,
      );
      store1.close();
    });

    test('SPARQL SELECT query retrieves solutions', () {
      store.insert(const NamedNode('http://example.com/s1'), const NamedNode('http://example.com/p1'), const NamedNode('http://example.com/o1'));
      store.insert(const NamedNode('http://example.com/s2'), const NamedNode('http://example.com/p2'), const NamedNode('http://example.com/o2'));

      final qResult = store.query('SELECT ?s WHERE { ?s <http://example.com/p1> ?o }');
      expect(qResult['type'], 'solutions');
      expect(qResult['result'], contains('http://example.com/s1'));
      expect(qResult['result'], isNot(contains('http://example.com/s2')));
    });

    test('SPARQL ASK query returns boolean', () {
      store.insert(const NamedNode('http://example.com/s1'), const NamedNode('http://example.com/p1'), const NamedNode('http://example.com/o1'));

      final askTrue = store.query('ASK { ?s <http://example.com/p1> ?o }');
      expect(askTrue['type'], 'boolean');
      expect(askTrue['result'], contains('"boolean":true'));

      final askFalse = store.query('ASK { ?s <http://example.com/p2> ?o }');
      expect(askFalse['type'], 'boolean');
      expect(askFalse['result'], contains('"boolean":false'));
    });

    test('SPARQL CONSTRUCT query returns graph', () {
      store.insert(const NamedNode('http://example.com/s1'), const NamedNode('http://example.com/p1'), const NamedNode('http://example.com/o1'));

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

      store.update(
        'INSERT DATA { <http://example.com/s1> <http://example.com/p1> <http://example.com/o1> }',
      );
      expect(store.length, 1);
      expect(
        store.contains(const NamedNode('http://example.com/s1'), const NamedNode('http://example.com/p1'), const NamedNode('http://example.com/o1')),
        isTrue,
      );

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
        final initStore = Store(tempDir);
        initStore.insert(
          const NamedNode('http://example.com/s'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        );
        expect(initStore.length, 1);
        initStore.close();

        final roStore = Store.readOnly(tempDir);
        expect(roStore.readOnly, isTrue);
        expect(roStore.length, 1);
        expect(
          roStore.contains(
            const NamedNode('http://example.com/s'),
            const NamedNode('http://example.com/p'),
            const NamedNode('http://example.com/o'),
          ),
          isTrue,
        );

        final selectRes = roStore.query('SELECT ?s WHERE { ?s ?p ?o }');
        expect(selectRes['type'], 'solutions');
        expect(selectRes['result'], contains('http://example.com/s'));

        expect(
          () => roStore.insert(const NamedNode('http://example.com/s2'), const NamedNode('http://example.com/p2'), const NamedNode('http://example.com/o2')),
          throwsStateError,
        );
        expect(
          () => roStore.remove(const NamedNode('http://example.com/s'), const NamedNode('http://example.com/p'), const NamedNode('http://example.com/o')),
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
        store.contains(const NamedNode('http://example.com/s'), const NamedNode('http://example.com/p'), const NamedNode('http://example.com/o')),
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
          store.contains(const NamedNode('http://example.com/s1'), const NamedNode('http://example.com/p1'), const NamedNode('http://example.com/o1')),
          isTrue,
        );
        expect(
          store.contains(const NamedNode('http://example.com/s2'), const NamedNode('http://example.com/p2'), const NamedNode('http://example.com/o2')),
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

    test('RDF 1.2 triple term insertion and containment', () {
      final s = const NamedNode('http://example.com/s');
      final p = const NamedNode('http://example.com/p');
      final innerS = const NamedNode('http://example.com/alice');
      final innerP = const NamedNode('http://example.com/knows');
      final innerO = const NamedNode('http://example.com/bob');
      final oTriple = Triple(innerS, innerP, innerO);

      expect(store.contains(s, p, oTriple), isFalse);

      store.insert(s, p, oTriple);
      expect(store.length, 1);
      expect(store.contains(s, p, oTriple), isTrue);
    });

    test('RDF 1.2 Triple constructor rejects invalid subject position', () {
      expect(
        () => Triple(
          const Literal('invalid-subject'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('SPARQL 1.2 query returns triple terms in JSON', () {
      final s = const NamedNode('http://example.com/s');
      final p = const NamedNode('http://example.com/p');
      final oTriple = const Triple(
        NamedNode('http://example.com/alice'),
        NamedNode('http://example.com/knows'),
        NamedNode('http://example.com/bob'),
      );
      store.insert(s, p, oTriple);

      final qResult = store.query('SELECT ?o WHERE { <http://example.com/s> <http://example.com/p> ?o }');
      expect(qResult['type'], 'solutions');
      expect(qResult['result'], contains('"type":"triple"'));
      expect(qResult['result'], contains('"subject":{"type":"uri","value":"http://example.com/alice"}'));
    });

    test('loadString and dump RDF 1.2 triple terms in Turtle and N-Triples', () {
      const turtleData = '@prefix ex: <http://example.com/> .\n'
          'ex:s ex:p <<( ex:alice ex:knows ex:bob )>> .';

      store.loadString(turtleData, format: RdfFormat.turtle, baseUri: 'http://example.com/');
      expect(store.length, 1);
      expect(
        store.contains(
          const NamedNode('http://example.com/s'),
          const NamedNode('http://example.com/p'),
          const Triple(
            NamedNode('http://example.com/alice'),
            NamedNode('http://example.com/knows'),
            NamedNode('http://example.com/bob'),
          ),
        ),
        isTrue,
      );

      final ntDump = store.dump(format: RdfFormat.nTriples);
      expect(
        ntDump.trim(),
        equals('<http://example.com/s> <http://example.com/p> <<( <http://example.com/alice> <http://example.com/knows> <http://example.com/bob> )>> .'),
      );
    });
  });
}

