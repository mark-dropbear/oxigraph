/// Base class for all Oxigraph exceptions.
abstract class OxigraphException implements Exception {
  /// The error message associated with this exception.
  final String message;

  /// Creates an [OxigraphException] with the given [message].
  const OxigraphException(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

/// An exception thrown when attempting to perform operations on a closed store.
class StoreClosedException extends OxigraphException {
  /// Creates a [StoreClosedException] with the given [message].
  const StoreClosedException([super.message = 'Store is closed']);
}

/// An exception thrown when attempting to perform write operations on a read-only store.
class StoreReadOnlyException extends OxigraphException {
  /// Creates a [StoreReadOnlyException] with the given [message].
  const StoreReadOnlyException([
    super.message = 'Cannot modify a read-only store',
  ]);
}

/// An exception thrown when a SPARQL query or update syntax error is encountered.
class SparqlSyntaxException extends OxigraphException {
  /// Creates a [SparqlSyntaxException] with the syntax error details in [message].
  const SparqlSyntaxException(super.message);
}

/// An exception thrown when a SPARQL query or update evaluation/runtime error occurs.
class SparqlEvaluationException extends OxigraphException {
  /// Creates a [SparqlEvaluationException] with the evaluation error details in [message].
  const SparqlEvaluationException(super.message);
}

/// An exception thrown when an RDF parsing or loader error occurs.
class RdfParseException extends OxigraphException {
  /// Creates an [RdfParseException] with the parsing error details in [message].
  const RdfParseException(super.message);
}
