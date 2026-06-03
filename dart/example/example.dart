// The example console application intentionally prints results to standard output.
// ignore_for_file: avoid_print
import 'package:oxigraph/oxigraph.dart';

void main() {
  print('=== Oxigraph Dart Wrapper Example ===\n');

  // 1. Create a new in-memory store
  final store = Store();
  print('In-memory store initialized.');

  // 2. Define some RDF Terms
  final s = const NamedNode('http://example.com/alice');
  final p = const NamedNode('http://example.com/knows');
  final o = const NamedNode('http://example.com/bob');

  // 3. Insert a triple
  store.insert(s, p, o);
  print('Inserted triple: Alice knows Bob.');
  print('Current store size: ${store.length}\n');

  // 4. Check if triple exists in the store
  if (store.contains(s, p, o)) {
    print('Store contains the triple!');
  }

  // 5. Insert another triple using Quad and Literal
  final oLiteral = const Literal('Bob has 42 friends', language: 'en');
  final quad = Quad(
    o,
    const NamedNode('http://example.com/description'),
    oLiteral,
  );
  store.add(quad);
  print('Added quad with Literal object: $quad');
  print('Current store size: ${store.length}\n');

  // 6. Run a SPARQL Query to retrieve who Alice knows and their descriptions
  print('Evaluating SPARQL SELECT query...');
  final queryResult = store.query('''
    SELECT ?friend ?desc WHERE {
      <http://example.com/alice> <http://example.com/knows> ?friend .
      OPTIONAL { ?friend <http://example.com/description> ?desc }
    }
  ''');

  print('Query Result:');
  if (queryResult is SolutionsResult) {
    print('Variables: ${queryResult.variables}');
    for (var i = 0; i < queryResult.bindings.length; i++) {
      final binding = queryResult.bindings[i];
      print('Solution #$i:');
      for (final entry in binding.entries) {
        print('  ?${entry.key} = ${entry.value}');
      }
    }
  }
  print('');

  // 7. Load external RDF data in Turtle format
  print('Loading RDF Turtle data into store...');
  const turtleData = '''
    @prefix ex: <http://example.com/> .
    ex:bob ex:knows ex:charlie .
    ex:charlie ex:name "Charlie" .
  ''';
  store.loadString(turtleData, format: RdfFormat.turtle);
  print('Current store size: ${store.length}\n');

  // 8. Dump the store contents back in N-Triples format
  print('Dumping store contents in N-Triples format:');
  final ntriplesDump = store.dump(format: RdfFormat.nTriples);
  print(ntriplesDump.trim());

  // 9. Close the store
  store.close();
  print('\nStore closed.');
}
