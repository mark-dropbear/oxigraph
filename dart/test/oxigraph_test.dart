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
      final oTyped = const Literal(
        '42',
        datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'),
      );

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

    test('quadsForPattern retrieves matching quads', () {
      final s1 = const NamedNode('http://example.com/s1');
      final s2 = const NamedNode('http://example.com/s2');
      final p1 = const NamedNode('http://example.com/p1');
      final p2 = const NamedNode('http://example.com/p2');
      final o1 = const NamedNode('http://example.com/o1');
      final o2 = const Literal('hello', language: 'en');
      final g1 = const NamedGraph(NamedNode('http://example.com/g1'));

      final q1 = Quad(s1, p1, o1);
      final q2 = Quad(s1, p2, o2, g1);
      final q3 = Quad(s2, p1, o1);

      store.add(q1);
      store.add(q2);
      store.add(q3);

      // Match all
      final allQuads = store.quadsForPattern();
      expect(allQuads.length, 3);
      expect(allQuads, contains(q1));
      expect(allQuads, contains(q2));
      expect(allQuads, contains(q3));

      // Match by subject
      final s1Quads = store.quadsForPattern(subject: s1);
      expect(s1Quads.length, 2);
      expect(s1Quads, contains(q1));
      expect(s1Quads, contains(q2));

      // Match by predicate
      final p2Quads = store.quadsForPattern(predicate: p2);
      expect(p2Quads.length, 1);
      expect(p2Quads.first, equals(q2));

      // Match by object
      final o1Quads = store.quadsForPattern(object: o1);
      expect(o1Quads.length, 2);
      expect(o1Quads, contains(q1));
      expect(o1Quads, contains(q3));

      // Match by graph name
      final defaultGraphQuads = store.quadsForPattern(
        graphName: const DefaultGraph(),
      );
      expect(defaultGraphQuads.length, 2);
      expect(defaultGraphQuads, contains(q1));
      expect(defaultGraphQuads, contains(q3));

      final g1Quads = store.quadsForPattern(graphName: g1);
      expect(g1Quads.length, 1);
      expect(g1Quads.first, equals(q2));

      // Match nonexistent
      final emptyQuads = store.quadsForPattern(
        subject: const NamedNode('http://example.com/nonexistent'),
      );
      expect(emptyQuads, isEmpty);

      // Invalid subject throws ArgumentError
      expect(
        () => store.quadsForPattern(subject: const Literal('literal-subj')),
        throwsArgumentError,
      );
    });

    test('Quad constructor validates subject position', () {
      expect(
        () => Quad(
          const Literal('invalid-subject'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        ),
        throwsA(isA<AssertionError>()),
      );

      expect(
        () => Quad(
          const Triple(
            NamedNode('http://example.com/s1'),
            NamedNode('http://example.com/p1'),
            NamedNode('http://example.com/o1'),
          ),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
      'on-disk persistence holds data across store instances with LocalFileSystem',
      () {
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
      },
    );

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
      store.insert(
        const NamedNode('http://example.com/s1'),
        const NamedNode('http://example.com/p1'),
        const NamedNode('http://example.com/o1'),
      );
      store.insert(
        const NamedNode('http://example.com/s2'),
        const NamedNode('http://example.com/p2'),
        const NamedNode('http://example.com/o2'),
      );

      final qResult = store.query(
        'SELECT ?s WHERE { ?s <http://example.com/p1> ?o }',
      );
      expect(qResult, isA<SolutionsResult>());
      final solutions = qResult as SolutionsResult;
      expect(
        solutions.bindings.map((b) => b['s']!.value),
        contains('http://example.com/s1'),
      );
      expect(
        solutions.bindings.map((b) => b['s']!.value),
        isNot(contains('http://example.com/s2')),
      );
    });

    test('SPARQL ASK query returns boolean', () {
      store.insert(
        const NamedNode('http://example.com/s1'),
        const NamedNode('http://example.com/p1'),
        const NamedNode('http://example.com/o1'),
      );

      final askTrue = store.query('ASK { ?s <http://example.com/p1> ?o }');
      expect(askTrue, isA<BooleanResult>());
      expect((askTrue as BooleanResult).value, isTrue);

      final askFalse = store.query('ASK { ?s <http://example.com/p2> ?o }');
      expect(askFalse, isA<BooleanResult>());
      expect((askFalse as BooleanResult).value, isFalse);
    });

    test('SPARQL CONSTRUCT query returns graph', () {
      store.insert(
        const NamedNode('http://example.com/s1'),
        const NamedNode('http://example.com/p1'),
        const NamedNode('http://example.com/o1'),
      );

      final constructResult = store.query('CONSTRUCT WHERE { ?s ?p ?o }');
      expect(constructResult, isA<GraphResult>());
      expect(
        (constructResult as GraphResult).quads.map((q) => q.subject.value),
        contains('http://example.com/s1'),
      );
    });

    test('SPARQL query syntax error throws SparqlSyntaxException', () {
      expect(
        () => store.query('INVALID QUERY'),
        throwsA(isA<SparqlSyntaxException>()),
      );
    });

    test('SPARQL UPDATE inserts and deletes data', () {
      expect(store.length, 0);

      store.update(
        'INSERT DATA { <http://example.com/s1> <http://example.com/p1> <http://example.com/o1> }',
      );
      expect(store.length, 1);
      expect(
        store.contains(
          const NamedNode('http://example.com/s1'),
          const NamedNode('http://example.com/p1'),
          const NamedNode('http://example.com/o1'),
        ),
        isTrue,
      );

      store.update('DELETE WHERE { <http://example.com/s1> ?p ?o }');
      expect(store.length, 0);
    });

    test('SPARQL update syntax error throws SparqlSyntaxException', () {
      expect(
        () => store.update('INVALID UPDATE'),
        throwsA(isA<SparqlSyntaxException>()),
      );
    });

    test('Read-only on-disk store works as expected', () {
      final fs = const LocalFileSystem();
      final tempDir = fs.systemTempDirectory.createTempSync(
        'oxigraph_readonly_test_',
      );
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

        final selectRes =
            roStore.query('SELECT ?s WHERE { ?s ?p ?o }') as SolutionsResult;
        expect(
          selectRes.bindings.map((b) => b['s']!.value),
          contains('http://example.com/s'),
        );

        expect(
          () => roStore.insert(
            const NamedNode('http://example.com/s2'),
            const NamedNode('http://example.com/p2'),
            const NamedNode('http://example.com/o2'),
          ),
          throwsA(isA<StoreReadOnlyException>()),
        );
        expect(
          () => roStore.remove(
            const NamedNode('http://example.com/s'),
            const NamedNode('http://example.com/p'),
            const NamedNode('http://example.com/o'),
          ),
          throwsA(isA<StoreReadOnlyException>()),
        );
        expect(
          () => roStore.update(
            'INSERT DATA { <http://example.com/s2> <http://example.com/p2> <http://example.com/o2> }',
          ),
          throwsA(isA<StoreReadOnlyException>()),
        );

        roStore.close();
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('Read-only store constructor validation', () {
      final memFs = MemoryFileSystem();
      final tempDir = memFs.directory('/db');
      expect(() => Store.readOnly(tempDir), throwsArgumentError);
    });

    test('loadString and dump works with Turtle and N-Triples', () {
      const turtleData =
          '@prefix ex: <http://example.com/> .\n'
          'ex:s ex:p ex:o .';

      store.loadString(
        turtleData,
        format: RdfFormat.turtle,
        baseUri: 'http://example.com/',
      );
      expect(store.length, 1);
      expect(
        store.contains(
          const NamedNode('http://example.com/s'),
          const NamedNode('http://example.com/p'),
          const NamedNode('http://example.com/o'),
        ),
        isTrue,
      );

      final turtleDump = store.dump(format: RdfFormat.turtle);
      expect(turtleDump, contains('<http://example.com/s>'));

      final ntDump = store.dump(format: RdfFormat.nTriples);
      expect(
        ntDump.trim(),
        equals(
          '<http://example.com/s> <http://example.com/p> <http://example.com/o> .',
        ),
      );
    });

    test('loadFile loads data correctly from disk', () {
      final fs = const LocalFileSystem();
      final tempFile = fs.systemTempDirectory
          .createTempSync('oxigraph_file_test_')
          .childFile('data.nt');
      try {
        tempFile.writeAsStringSync(
          '<http://example.com/s1> <http://example.com/p1> <http://example.com/o1> .\n'
          '<http://example.com/s2> <http://example.com/p2> <http://example.com/o2> .\n',
        );

        store.loadFile(tempFile.path, format: RdfFormat.nTriples);
        expect(store.length, 2);
        expect(
          store.contains(
            const NamedNode('http://example.com/s1'),
            const NamedNode('http://example.com/p1'),
            const NamedNode('http://example.com/o1'),
          ),
          isTrue,
        );
        expect(
          store.contains(
            const NamedNode('http://example.com/s2'),
            const NamedNode('http://example.com/p2'),
            const NamedNode('http://example.com/o2'),
          ),
          isTrue,
        );
      } finally {
        tempFile.parent.deleteSync(recursive: true);
      }
    });

    test('loading malformed RDF throws RdfParseException', () {
      expect(
        () => store.loadString('INVALID RDF DATA', format: RdfFormat.turtle),
        throwsA(isA<RdfParseException>()),
      );

      expect(
        () => store.loadFile(
          '/nonexistent/file/path.nt',
          format: RdfFormat.nTriples,
        ),
        throwsA(isA<RdfParseException>()),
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

      expect(
        () => Triple(
          const Triple(
            NamedNode('http://example.com/s1'),
            NamedNode('http://example.com/p1'),
            NamedNode('http://example.com/o1'),
          ),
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

      final qResult = store.query(
        'SELECT ?o WHERE { <http://example.com/s> <http://example.com/p> ?o }',
      );
      expect(qResult, isA<SolutionsResult>());
      final solutions = qResult as SolutionsResult;
      expect(solutions.bindings.first['o'], equals(oTriple));
    });

    test('loadString and dump RDF 1.2 triple terms in Turtle and N-Triples', () {
      const turtleData =
          '@prefix ex: <http://example.com/> .\n'
          'ex:s ex:p <<( ex:alice ex:knows ex:bob )>> .';

      store.loadString(
        turtleData,
        format: RdfFormat.turtle,
        baseUri: 'http://example.com/',
      );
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
        equals(
          '<http://example.com/s> <http://example.com/p> <<( <http://example.com/alice> <http://example.com/knows> <http://example.com/bob> )>> .',
        ),
      );
    });

    group('SPARQL 1.2 Specification Compliance Examples', () {
      test('Example 1: Adding some triples to a graph', () {
        store.insert(
          const NamedNode('http://example/book1'),
          const NamedNode('http://example.org/ns#price'),
          const Literal(
            '42',
            datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'),
          ),
        );
        expect(store.length, 1);

        store.update('''
          PREFIX dc: <http://purl.org/dc/elements/1.1/>
          INSERT DATA
          {
            <http://example/book1> dc:title "A new book" ;
                                   dc:creator "A.N.Other" .
          }
        ''');

        expect(store.length, 3);
        expect(
          store.contains(
            const NamedNode('http://example/book1'),
            const NamedNode('http://example.org/ns#price'),
            const Literal(
              '42',
              datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'),
            ),
          ),
          isTrue,
        );
        expect(
          store.contains(
            const NamedNode('http://example/book1'),
            const NamedNode('http://purl.org/dc/elements/1.1/title'),
            const Literal('A new book'),
          ),
          isTrue,
        );
        expect(
          store.contains(
            const NamedNode('http://example/book1'),
            const NamedNode('http://purl.org/dc/elements/1.1/creator'),
            const Literal('A.N.Other'),
          ),
          isTrue,
        );
      });

      test('Example 2: Adding a triple to a named graph', () {
        final bookStoreGraph = const NamedGraph(
          NamedNode('http://example/bookStore'),
        );

        store.insert(
          const NamedNode('http://example/book1'),
          const NamedNode('http://purl.org/dc/elements/1.1/title'),
          const Literal('Fundamentals of Compiler Design'),
          bookStoreGraph,
        );
        expect(store.length, 1);

        store.update('''
          PREFIX dc: <http://purl.org/dc/elements/1.1/>
          PREFIX ns: <http://example.org/ns#>
          INSERT DATA
          { GRAPH <http://example/bookStore> { <http://example/book1>  ns:price  42 } }
        ''');

        expect(store.length, 2);
        expect(
          store.contains(
            const NamedNode('http://example/book1'),
            const NamedNode('http://purl.org/dc/elements/1.1/title'),
            const Literal('Fundamentals of Compiler Design'),
            bookStoreGraph,
          ),
          isTrue,
        );
        expect(
          store.contains(
            const NamedNode('http://example/book1'),
            const NamedNode('http://example.org/ns#price'),
            const Literal(
              '42',
              datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'),
            ),
            bookStoreGraph,
          ),
          isTrue,
        );
      });

      test('Example 3: Adding a reifying triple', () {
        final bob = const NamedNode('http://www.example.org/bob');
        final age = const NamedNode('http://www.example.org/age');
        final literal23 = const Literal(
          '23',
          datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'),
        );

        // Part 1: Insert reifying triple term only
        store.update('''
          PREFIX : <http://www.example.org/>
          INSERT DATA
          { :alice :claims << :bob :age 23 >> . }
        ''');

        // As discussed, this inserts the reifying triple pattern which consists of 2 triples:
        // 1. :alice :claims _:b
        // 2. _:b rdf:reifies <<( :bob :age 23 )>>
        expect(store.length, 2);

        // Check that :alice :claims << :bob :age 23 >> matches in SPARQL
        final askReified = store.query('''
          PREFIX : <http://www.example.org/>
          ASK { :alice :claims << :bob :age 23 >> }
        ''');
        expect(askReified, isA<BooleanResult>());
        expect((askReified as BooleanResult).value, isTrue);

        // The default graph must NOT contain the asserted triple :bob :age 23
        expect(store.contains(bob, age, literal23), isFalse);

        // Clean up Part 1 by deleting the reified triple.
        // We use DELETE-WHERE with a variable for the reifier to avoid the spargebra/oxigraph unwrap panic on blank nodes in DELETE templates.
        store.update('''
          PREFIX : <http://www.example.org/>
          PREFIX rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#>
          DELETE {
            :alice :claims ?reifier .
            ?reifier rdf:reifies <<( :bob :age 23 )>> .
          }
          WHERE {
            :alice :claims ?reifier .
            ?reifier rdf:reifies <<( :bob :age 23 )>> .
          }
        ''');
        expect(store.length, 0);

        // Part 2: Explicitly insert both reifying triple and asserted triple
        store.update('''
          PREFIX : <http://www.example.org/>
          INSERT DATA
          {
            :alice :claims << :bob :age 23 >>.
            :bob :age 23.
          }
        ''');

        // Total triples in default graph = 3 (2 for reified triple, 1 for asserted)
        expect(store.length, 3);
        final askReified2 = store.query('''
          PREFIX : <http://www.example.org/>
          ASK { :alice :claims << :bob :age 23 >> }
        ''');
        expect(askReified2, isA<BooleanResult>());
        expect((askReified2 as BooleanResult).value, isTrue);
        expect(store.contains(bob, age, literal23), isTrue);
      });

      test('Example 4: Removing triples from a graph', () {
        final book2 = const NamedNode('http://example/book2');
        final price = const NamedNode('http://example.org/ns#price');
        final title = const NamedNode('http://purl.org/dc/elements/1.1/title');
        final creator = const NamedNode(
          'http://purl.org/dc/elements/1.1/creator',
        );
        final literal42 = const Literal(
          '42',
          datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'),
        );
        final dcTitle = const Literal('David Copperfield');
        final dcCreator = const Literal('Edmund Wells');

        store.insert(book2, price, literal42);
        store.insert(book2, title, dcTitle);
        store.insert(book2, creator, dcCreator);
        expect(store.length, 3);

        store.update('''
          PREFIX dc: <http://purl.org/dc/elements/1.1/>
          DELETE DATA
          {
            <http://example/book2> dc:title "David Copperfield" ;
                                   dc:creator "Edmund Wells" .
          }
        ''');

        expect(store.length, 1);
        expect(store.contains(book2, price, literal42), isTrue);
        expect(store.contains(book2, title, dcTitle), isFalse);
        expect(store.contains(book2, creator, dcCreator), isFalse);
      });

      test(
        'Example 5: Removing a triple from a named graph and inserting another',
        () {
          final bookStoreGraph = const NamedGraph(
            NamedNode('http://example/bookStore'),
          );
          final book1 = const NamedNode('http://example/book1');
          final title = const NamedNode(
            'http://purl.org/dc/elements/1.1/title',
          );
          final typoTitle = const Literal('Fundamentals of Compiler Desing');
          final correctTitle = const Literal('Fundamentals of Compiler Design');

          store.insert(book1, title, typoTitle, bookStoreGraph);
          expect(store.length, 1);

          store.update('''
          PREFIX dc: <http://purl.org/dc/elements/1.1/>
          DELETE DATA
          { GRAPH <http://example/bookStore> { <http://example/book1>  dc:title  "Fundamentals of Compiler Desing" } } ;

          PREFIX dc: <http://purl.org/dc/elements/1.1/>
          INSERT DATA
          { GRAPH <http://example/bookStore> { <http://example/book1>  dc:title  "Fundamentals of Compiler Design" } }
        ''');

          expect(store.length, 1);
          expect(
            store.contains(book1, title, typoTitle, bookStoreGraph),
            isFalse,
          );
          expect(
            store.contains(book1, title, correctTitle, bookStoreGraph),
            isTrue,
          );
        },
      );

      test('Example 6: Removing a reifying triple', () {
        final bob = const NamedNode('http://www.example.org/bob');
        final age = const NamedNode('http://www.example.org/age');
        final literal23 = const Literal(
          '23',
          datatype: NamedNode('http://www.w3.org/2001/XMLSchema#integer'),
        );

        // Part 1: deleting the reified triple first should not delete the asserted triple
        store.update('''
          PREFIX : <http://www.example.org/>
          INSERT DATA {
            :alice :claims << :bob :age 23 >>.
            :bob :age 23.
          }
        ''');
        // 2 triples for reified triple, 1 triple for asserted
        expect(store.length, 3);

        // Deleting the reified triple
        // We use DELETE-WHERE with a variable for the reifier to avoid the spargebra/oxigraph unwrap panic on blank nodes in DELETE templates.
        store.update('''
          PREFIX : <http://www.example.org/>
          PREFIX rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#>
          DELETE {
            :alice :claims ?reifier .
            ?reifier rdf:reifies <<( :bob :age 23 )>> .
          }
          WHERE {
            :alice :claims ?reifier .
            ?reifier rdf:reifies <<( :bob :age 23 )>> .
          }
        ''');

        // After deleting the reified triple, the asserted triple :bob :age 23 MUST still be present
        expect(store.length, 1);
        expect(store.contains(bob, age, literal23), isTrue);

        // Finally, delete the asserted triple
        store.update('''
          PREFIX : <http://www.example.org/>
          DELETE DATA
          {
            :bob :age 23 .
          }
        ''');
        expect(store.length, 0);

        // Part 2: deleting the asserted triple first should not delete the reifying triple
        store.update('''
          PREFIX : <http://www.example.org/>
          INSERT DATA {
            :alice :claims << :bob :age 23 >>.
            :bob :age 23.
          }
        ''');
        expect(store.length, 3);

        store.update('''
          PREFIX : <http://www.example.org/>
          DELETE DATA
          {
            :bob :age 23 .
          }
        ''');
        // The asserted triple is gone, but the 2 triples representing the reified triple are still present
        expect(store.length, 2);
        expect(store.contains(bob, age, literal23), isFalse);
        final askReified = store.query('''
          PREFIX : <http://www.example.org/>
          ASK { :alice :claims << :bob :age 23 >> }
        ''');
        expect(askReified, isA<BooleanResult>());
        expect((askReified as BooleanResult).value, isTrue);
      });
    });
  });
}
