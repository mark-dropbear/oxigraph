import 'package:meta/meta.dart';

/// Base class for all RDF terms.
@immutable
sealed class Term {
  /// The string representation/value of the term.
  final String value;

  /// Creates a [Term] with the given [value].
  const Term(this.value);

  @override
  bool operator ==(Object other);

  @override
  int get hashCode;
}

/// Represents an RDF Named Node (IRI).
@immutable
class NamedNode extends Term {
  /// Creates a [NamedNode] with the given [value] IRI.
  const NamedNode(super.value);

  @override
  bool operator ==(Object other) => other is NamedNode && value == other.value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => '<$value>';
}

/// Represents an RDF Blank Node.
@immutable
class BlankNode extends Term {
  /// Creates a [BlankNode] with the given [value] identifier.
  const BlankNode(super.value);

  @override
  bool operator ==(Object other) => other is BlankNode && value == other.value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => '_:$value';
}

/// Represents an RDF Literal.
@immutable
class Literal extends Term {
  /// Optional language tag (e.g., 'en').
  final String? language;

  /// The RDF datatype.
  final NamedNode datatype;

  /// Creates an RDF [Literal] with the given [value], and optional [language] and [datatype].
  const Literal(
    super.value, {
    this.language,
    NamedNode? datatype,
  }) : datatype = datatype ??
            (language != null
                ? const NamedNode('http://www.w3.org/1999/02/22-rdf-syntax-ns#langString')
                : const NamedNode('http://www.w3.org/2001/XMLSchema#string'));

  @override
  bool operator ==(Object other) =>
      other is Literal &&
      value == other.value &&
      language == other.language &&
      datatype == other.datatype;

  @override
  int get hashCode => Object.hash(value, language, datatype);

  @override
  String toString() {
    final buffer = StringBuffer()..write('"$value"');
    if (language != null) {
      buffer.write('@$language');
    } else if (datatype.value != 'http://www.w3.org/2001/XMLSchema#string') {
      buffer.write('^^$datatype');
    }
    return buffer.toString();
  }
}

/// Base class for RDF graph names.
@immutable
sealed class GraphName {
  /// Const constructor for subclasses.
  const GraphName();

  @override
  bool operator ==(Object other);

  @override
  int get hashCode;
}

/// Represents the default graph.
@immutable
class DefaultGraph extends GraphName {
  /// Creates a reference to the [DefaultGraph].
  const DefaultGraph();

  @override
  bool operator ==(Object other) => other is DefaultGraph;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'DefaultGraph';
}

/// Represents a named graph identified by a [NamedNode].
@immutable
class NamedGraph extends GraphName {
  /// The name of the graph.
  final NamedNode name;

  /// Creates a [NamedGraph] with the given [name].
  const NamedGraph(this.name);

  @override
  bool operator ==(Object other) => other is NamedGraph && name == other.name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'NamedGraph($name)';
}

/// Represents an RDF quad consisting of a subject, predicate, object, and graph name.
@immutable
class Quad {
  /// The subject of the quad (must be [NamedNode] or [BlankNode]).
  final Term subject;

  /// The predicate of the quad.
  final NamedNode predicate;

  /// The object of the quad.
  final Term object;

  /// The graph name containing the quad.
  final GraphName graphName;

  /// Creates an RDF [Quad] with a [subject], [predicate], [object], and optional [graphName].
  const Quad(
    this.subject,
    this.predicate,
    this.object, [
    this.graphName = const DefaultGraph(),
  ]) : assert(subject is NamedNode || subject is BlankNode,
            'Subject of a quad must be a NamedNode or BlankNode');

  @override
  bool operator ==(Object other) =>
      other is Quad &&
      subject == other.subject &&
      predicate == other.predicate &&
      object == other.object &&
      graphName == other.graphName;

  @override
  int get hashCode => Object.hash(subject, predicate, object, graphName);
  @override
  String toString() => '$subject $predicate $object $graphName .';
}

/// Represents an RDF 1.2 Triple Term (quoted triple).
///
/// Triple terms are treated as RDF [Term]s and can be placed in the object position.
@immutable
class Triple extends Term {
  /// The subject of the triple (must be [NamedNode] or [BlankNode]).
  final Term subject;

  /// The predicate of the triple.
  final NamedNode predicate;

  /// The object of the triple.
  final Term object;

  /// Creates an RDF 1.2 [Triple] term with a [subject], [predicate], and [object].
  const Triple(this.subject, this.predicate, this.object)
      : assert(subject is NamedNode || subject is BlankNode,
            'Subject of a triple term must be a NamedNode or BlankNode'),
        super('');

  @override
  String get value => toString();

  @override
  bool operator ==(Object other) =>
      other is Triple &&
      subject == other.subject &&
      predicate == other.predicate &&
      object == other.object;

  @override
  int get hashCode => Object.hash(subject, predicate, object);

  @override
  String toString() => '<<( $subject $predicate $object )>>';
}

