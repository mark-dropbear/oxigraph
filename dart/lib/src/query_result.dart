import 'dart:convert';
import '../oxigraph.dart';

/// Base class for SPARQL query results.
sealed class QueryResult {
  /// Const constructor for subclasses.
  const QueryResult();
}

/// Represents the boolean result of a SPARQL ASK query.
class BooleanResult extends QueryResult {
  /// The boolean result value.
  final bool value;

  /// Creates a [BooleanResult] with the given boolean value.
  // ignore: avoid_positional_boolean_parameters
  const BooleanResult(this.value);

  @override
  String toString() => 'BooleanResult($value)';
}

/// Represents the binding solutions of a SPARQL SELECT query.
class SolutionsResult extends QueryResult {
  /// The variable names selected in the query.
  final List<String> variables;

  /// The list of solution bindings. Each solution maps variable names to their bound [Term] values.
  final List<Map<String, Term>> bindings;

  /// Creates a [SolutionsResult] with [variables] and solution [bindings].
  const SolutionsResult(this.variables, this.bindings);

  @override
  String toString() => 'SolutionsResult(variables: $variables, bindingsCount: ${bindings.length})';
}

/// Represents the graph/dataset result of a SPARQL CONSTRUCT or DESCRIBE query.
class GraphResult extends QueryResult {
  /// The set of triples/quads returned by the query.
  final Set<Quad> quads;

  /// Creates a [GraphResult] with the set of [quads].
  const GraphResult(this.quads);

  @override
  String toString() => 'GraphResult(quadsCount: ${quads.length})';
}

/// Parses a JSON decoded map returned by the SPARQL engine into a [QueryResult].
QueryResult parseQueryResult(Map<String, dynamic> decoded) {
  final type = decoded['type'] as String;
  switch (type) {
    case 'boolean':
      final resJson = jsonDecode(decoded['result'] as String) as Map<String, dynamic>;
      return BooleanResult(resJson['boolean'] as bool);
    case 'solutions':
      final resJson = jsonDecode(decoded['result'] as String) as Map<String, dynamic>;
      final head = resJson['head'] as Map<String, dynamic>;
      final vars = List<String>.from(head['vars'] as List);
      final results = resJson['results'] as Map<String, dynamic>;
      final bindingsList = results['bindings'] as List;
      final bindings = <Map<String, Term>>[];
      for (final binding in bindingsList) {
        final bMap = binding as Map<String, dynamic>;
        final solution = <String, Term>{};
        for (final entry in bMap.entries) {
          solution[entry.key] = parseTermFromJson(entry.value as Map<String, dynamic>);
        }
        bindings.add(solution);
      }
      return SolutionsResult(vars, bindings);
    case 'graph':
      final ntData = decoded['result'] as String;
      return GraphResult(_parseNTriples(ntData));
    default:
      throw ArgumentError('Unknown SPARQL query result type: $type');
  }
}

/// Parses a term from its SPARQL JSON representation.
Term parseTermFromJson(Map<String, dynamic> json) {
  final type = json['type'] as String;
  if (type == 'triple') {
    final valueMap = json['value'] as Map<String, dynamic>;
    final subject = parseTermFromJson(valueMap['subject'] as Map<String, dynamic>);
    final predicate = parseTermFromJson(valueMap['predicate'] as Map<String, dynamic>) as NamedNode;
    final object = parseTermFromJson(valueMap['object'] as Map<String, dynamic>);
    return Triple(subject, predicate, object);
  }
  final value = json['value'] as String;
  switch (type) {
    case 'uri':
      return NamedNode(value);
    case 'bnode':
      return BlankNode(value);
    case 'literal':
      final lang = json['xml:lang'] as String?;
      final datatype = json['datatype'] as String?;
      if (lang != null) {
        return Literal(value, language: lang);
      } else if (datatype != null) {
        return Literal(value, datatype: NamedNode(datatype));
      } else {
        return Literal(value);
      }
    default:
      throw ArgumentError('Unknown SPARQL JSON term type: $type');
  }
}

Set<Quad> _parseNTriples(String ntData) {
  if (ntData.trim().isEmpty) return const {};
  final tempStore = Store();
  try {
    tempStore.loadString(ntData, format: RdfFormat.nTriples);
    final solutions = tempStore.query('SELECT ?s ?p ?o WHERE { ?s ?p ?o }') as SolutionsResult;
    final result = <Quad>{};
    for (final binding in solutions.bindings) {
      final s = binding['s']!;
      final p = binding['p']! as NamedNode;
      final o = binding['o']!;
      result.add(Quad(s, p, o));
    }
    return result;
  } finally {
    tempStore.close();
  }
}
