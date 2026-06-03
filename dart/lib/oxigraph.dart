/// A Dart FFI binding for the fast, concurrent, and robust Oxigraph RDF graph database engine.
///
/// Features include:
/// * In-memory and persistent on-disk (RocksDB-backed) databases.
/// * Support for SPARQL 1.1/1.2 Query and Update.
/// * Parsing and serialization for multiple RDF formats (Turtle, TriG, N-Triples, N-Quads, RDF/XML, JSON-LD).
/// * Compliance with RDF 1.2 specifications (including Triple Terms / Reification).
///
/// ### Example
///
/// ```dart
/// import 'package:oxigraph/oxigraph.dart';
///
/// void main() {
///   final store = Store();
///   store.insert(
///     const NamedNode('http://example.com/s'),
///     const NamedNode('http://example.com/p'),
///     const Literal('hello'),
///   );
///   print(store.length); // 1
///   store.close();
/// }
/// ```
library;

import 'dart:convert';
import 'dart:ffi';

import 'package:ffi/ffi.dart';
import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:path/path.dart' as p;

import 'src/exception.dart';
import 'src/model.dart';
import 'src/query_result.dart';

export 'src/exception.dart';
export 'src/model.dart';
export 'src/query_result.dart';

/// The supported RDF serialization and dataset formats.
enum RdfFormat {
  /// The [N3](https://w3c.github.io/N3/spec/) format.
  n3('n3'),

  /// The [N-Quads](https://www.w3.org/TR/n-quads/) dataset format.
  nQuads('nquads'),

  /// The [N-Triples](https://www.w3.org/TR/n-triples/) graph format.
  nTriples('ntriples'),

  /// The [RDF/XML](https://www.w3.org/TR/rdf-syntax-grammar/) graph format.
  rdfXml('rdfxml'),

  /// The [TriG](https://www.w3.org/TR/trig/) dataset format.
  trig('trig'),

  /// The [Turtle](https://www.w3.org/TR/turtle/) graph format.
  turtle('turtle'),

  /// The [JSON-LD](https://www.w3.org/TR/json-ld/) dataset format.
  jsonLd('jsonld');

  /// The internal string value parsed by the FFI bridge.
  final String value;

  const RdfFormat(this.value);
}

// FFI signatures linked to the native library
@Native<Pointer<Void> Function()>(symbol: 'oxigraph_store_new')
external Pointer<Void> _storeNew();

@Native<Void Function(Pointer<Void>)>(symbol: 'oxigraph_store_free')
external void _storeFree(Pointer<Void> store);

@Native<
  Int32 Function(
    Pointer<Void>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
  )
>(symbol: 'oxigraph_store_insert')
external int _storeInsert(
  Pointer<Void> store,
  int sType,
  Pointer<Utf8> sVal,
  Pointer<Utf8> pVal,
  int oType,
  Pointer<Utf8> oVal,
  Pointer<Utf8> oLang,
  Pointer<Utf8> oDatatype,
  int gType,
  Pointer<Utf8> gVal,
);

@Native<
  Int32 Function(
    Pointer<Void>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
  )
>(symbol: 'oxigraph_store_contains')
external int _storeContains(
  Pointer<Void> store,
  int sType,
  Pointer<Utf8> sVal,
  Pointer<Utf8> pVal,
  int oType,
  Pointer<Utf8> oVal,
  Pointer<Utf8> oLang,
  Pointer<Utf8> oDatatype,
  int gType,
  Pointer<Utf8> gVal,
);

@Native<
  Int32 Function(
    Pointer<Void>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
  )
>(symbol: 'oxigraph_store_remove')
external int _storeRemove(
  Pointer<Void> store,
  int sType,
  Pointer<Utf8> sVal,
  Pointer<Utf8> pVal,
  int oType,
  Pointer<Utf8> oVal,
  Pointer<Utf8> oLang,
  Pointer<Utf8> oDatatype,
  int gType,
  Pointer<Utf8> gVal,
);

@Native<Pointer<Void> Function(Pointer<Utf8>)>(symbol: 'oxigraph_store_open')
external Pointer<Void> _storeOpen(Pointer<Utf8> path);

@Native<Pointer<Void> Function(Pointer<Utf8>)>(
  symbol: 'oxigraph_store_open_read_only',
)
external Pointer<Void> _storeOpenReadOnly(Pointer<Utf8> path);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>(
  symbol: 'oxigraph_store_query',
)
external Pointer<Utf8> _storeQuery(Pointer<Void> store, Pointer<Utf8> query);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>(
  symbol: 'oxigraph_store_update',
)
external Pointer<Utf8> _storeUpdate(Pointer<Void> store, Pointer<Utf8> update);

@Native<
  Pointer<Utf8> Function(
    Pointer<Void>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
  )
>(symbol: 'oxigraph_store_load')
external Pointer<Utf8> _storeLoad(
  Pointer<Void> store,
  Pointer<Utf8> dataOrPath,
  int isFile,
  Pointer<Utf8> format,
  Pointer<Utf8> baseIri,
  Pointer<Utf8> graphName,
);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>)>(
  symbol: 'oxigraph_store_dump',
)
external Pointer<Utf8> _storeDump(
  Pointer<Void> store,
  Pointer<Utf8> format,
  Pointer<Utf8> graphName,
);

@Native<
  Pointer<Utf8> Function(
    Pointer<Void>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Pointer<Utf8>,
    Int32,
    Pointer<Utf8>,
  )
>(symbol: 'oxigraph_store_quads_for_pattern')
external Pointer<Utf8> _storeQuadsForPattern(
  Pointer<Void> store,
  int sType,
  Pointer<Utf8> sVal,
  Pointer<Utf8> pVal,
  int oType,
  Pointer<Utf8> oVal,
  Pointer<Utf8> oLang,
  Pointer<Utf8> oDatatype,
  int gType,
  Pointer<Utf8> gVal,
);

@Native<Void Function(Pointer<Utf8>)>(symbol: 'oxigraph_free_string')
external void _freeString(Pointer<Utf8> ptr);

@Native<Uint64 Function(Pointer<Void>)>(symbol: 'oxigraph_store_len')
external int _storeLen(Pointer<Void> store);

/// A Dart wrapper around the Rust Oxigraph Store.
class Store implements Finalizable {
  Pointer<Void> _ptr;

  /// Whether this store is read-only.
  final bool readOnly;

  static final NativeFinalizer _finalizer = NativeFinalizer(
    Native.addressOf(_storeFree),
  );

  /// Creates a [Store] instance wrapping the raw FFI pointer [_ptr].
  Store._internal(this._ptr, {required this.readOnly}) {
    _finalizer.attach(this, _ptr, detach: this);
  }

  /// Creates a new [Store].
  ///
  /// If the optional [directory] is provided and represents a local file system,
  /// the database is persisted on disk in that directory. Otherwise, a temporary
  /// in-memory database is created.
  factory Store([Directory? directory]) {
    Pointer<Void> ptr = nullptr;
    String? localPath;
    if (directory != null) {
      if (directory.fileSystem is LocalFileSystem) {
        localPath = directory.path;
      } else {
        // Fall back to in-memory store for virtual filesystems (e.g. MemoryFileSystem)
        ptr = _storeNew();
      }
    }

    if (ptr == nullptr && localPath != null) {
      final absolutePath = p.absolute(localPath);
      final pathPtr = absolutePath.toNativeUtf8();
      try {
        ptr = _storeOpen(pathPtr);
      } finally {
        malloc.free(pathPtr);
      }
    } else if (ptr == nullptr) {
      ptr = _storeNew();
    }

    if (ptr.address == 0) {
      throw StateError('Failed to create/open Oxigraph store');
    }

    return Store._internal(ptr, readOnly: false);
  }

  /// Creates a read-only [Store] from disk.
  ///
  /// The [directory] must represent a directory on a local file system.
  ///
  /// Throws an [ArgumentError] if the [directory] is not on a local file system.
  /// Throws a [StateError] if the store fails to open.
  factory Store.readOnly(Directory directory) {
    if (directory.fileSystem is! LocalFileSystem) {
      throw ArgumentError(
        'Read-only stores are not supported on virtual filesystems.',
      );
    }
    final absolutePath = p.absolute(directory.path);
    final pathPtr = absolutePath.toNativeUtf8();
    Pointer<Void> ptr;
    try {
      ptr = _storeOpenReadOnly(pathPtr);
    } finally {
      malloc.free(pathPtr);
    }

    if (ptr.address == 0) {
      throw StateError('Failed to open Oxigraph store in read-only mode');
    }

    return Store._internal(ptr, readOnly: true);
  }

  /// Inserts a quad or triple into this store.
  ///
  /// The [subject] must be a [NamedNode] or a [BlankNode].
  /// The [predicate] must be a [NamedNode].
  /// The [object] can be a [NamedNode], [BlankNode], [Literal], or [Triple].
  /// The optional [graphName] defaults to [DefaultGraph].
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [StoreReadOnlyException] if attempting to write to a read-only store.
  void insert(
    Term subject,
    NamedNode predicate,
    Term object, [
    GraphName graphName = const DefaultGraph(),
  ]) {
    if (_ptr.address == 0) throw const StoreClosedException();
    if (readOnly) throw const StoreReadOnlyException();
    using((Arena arena) {
      final sq = _serializeQuad(subject, predicate, object, graphName, arena);
      final res = _storeInsert(
        _ptr,
        sq.sType,
        sq.sVal,
        sq.pVal,
        sq.oType,
        sq.oVal,
        sq.oLang,
        sq.oDatatype,
        sq.gType,
        sq.gVal,
      );
      if (res != 0) {
        throw ArgumentError('Failed to insert quad (error code $res).');
      }
    });
  }

  /// Whether this store contains a matching triple or quad.
  ///
  /// The pattern match restricts subject/predicate/object/graphName parameters.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  bool contains(
    Term subject,
    NamedNode predicate,
    Term object, [
    GraphName graphName = const DefaultGraph(),
  ]) {
    if (_ptr.address == 0) throw const StoreClosedException();
    return using((Arena arena) {
      final sq = _serializeQuad(subject, predicate, object, graphName, arena);
      final res = _storeContains(
        _ptr,
        sq.sType,
        sq.sVal,
        sq.pVal,
        sq.oType,
        sq.oVal,
        sq.oLang,
        sq.oDatatype,
        sq.gType,
        sq.gVal,
      );
      return res == 1;
    });
  }

  /// Removes a quad or triple from this store.
  ///
  /// The [subject] must be a [NamedNode] or a [BlankNode].
  /// The [predicate] must be a [NamedNode].
  /// The [object] can be a [NamedNode], [BlankNode], [Literal], or [Triple].
  /// The optional [graphName] defaults to [DefaultGraph].
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [StoreReadOnlyException] if attempting to write to a read-only store.
  void remove(
    Term subject,
    NamedNode predicate,
    Term object, [
    GraphName graphName = const DefaultGraph(),
  ]) {
    if (_ptr.address == 0) throw const StoreClosedException();
    if (readOnly) throw const StoreReadOnlyException();
    using((Arena arena) {
      final sq = _serializeQuad(subject, predicate, object, graphName, arena);
      final res = _storeRemove(
        _ptr,
        sq.sType,
        sq.sVal,
        sq.pVal,
        sq.oType,
        sq.oVal,
        sq.oLang,
        sq.oDatatype,
        sq.gType,
        sq.gVal,
      );
      if (res != 0) {
        throw ArgumentError('Failed to remove quad (error code $res).');
      }
    });
  }

  /// Inserts the specified [quad] into this store.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [StoreReadOnlyException] if attempting to write to a read-only store.
  void add(Quad quad) =>
      insert(quad.subject, quad.predicate, quad.object, quad.graphName);

  /// Removes the specified [quad] from this store.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [StoreReadOnlyException] if attempting to write to a read-only store.
  void delete(Quad quad) =>
      remove(quad.subject, quad.predicate, quad.object, quad.graphName);

  /// Whether this store contains the specified [quad].
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  bool containsQuad(Quad quad) =>
      contains(quad.subject, quad.predicate, quad.object, quad.graphName);

  /// Evaluates a SPARQL 1.1/1.2 query on this store.
  ///
  /// Evaluates the [query] string.
  ///
  /// Returns the query result as a [QueryResult] (which can be a [BooleanResult], [SolutionsResult], or [GraphResult]).
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [SparqlSyntaxException] or a [SparqlEvaluationException] if the query is invalid or fails to execute.
  QueryResult query(String query) {
    if (_ptr.address == 0) throw const StoreClosedException();
    return using((Arena arena) {
      final queryPtr = query.toNativeUtf8(allocator: arena);
      final resPtr = _storeQuery(_ptr, queryPtr);
      if (resPtr.address == 0) {
        throw const SparqlEvaluationException(
          'Query execution failed to return a result.',
        );
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          final msg = decoded['message'] as String;
          if (msg.contains('Syntax error:')) {
            throw SparqlSyntaxException(msg);
          } else {
            throw SparqlEvaluationException(msg);
          }
        }
        return parseQueryResult(decoded);
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Evaluates a SPARQL 1.1/1.2 update on this store.
  ///
  /// Evaluates the [update] string.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [StoreReadOnlyException] if attempting to update a read-only store.
  /// Throws a [SparqlSyntaxException] or a [SparqlEvaluationException] if the update is invalid or fails to execute.
  void update(String update) {
    if (_ptr.address == 0) throw const StoreClosedException();
    if (readOnly) throw const StoreReadOnlyException();
    using((Arena arena) {
      final updatePtr = update.toNativeUtf8(allocator: arena);
      final resPtr = _storeUpdate(_ptr, updatePtr);
      if (resPtr.address == 0) {
        throw const SparqlEvaluationException(
          'Update execution failed to return a result.',
        );
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          final msg = decoded['message'] as String;
          if (msg.contains('Syntax error:')) {
            throw SparqlSyntaxException(msg);
          } else {
            throw SparqlEvaluationException(msg);
          }
        }
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Loads RDF data from a string into this store.
  ///
  /// Loads the RDF serialization in [data] using the specified [format].
  /// Optionally uses [baseUri] to resolve relative IRIs and [graphName] as the target graph IRI.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [StoreReadOnlyException] if attempting to write to a read-only store.
  /// Throws an [RdfParseException] if loading or parsing fails.
  void loadString(
    String data, {
    required RdfFormat format,
    String? baseUri,
    String? graphName,
  }) {
    if (_ptr.address == 0) throw const StoreClosedException();
    if (readOnly) throw const StoreReadOnlyException();
    using((Arena arena) {
      final dataPtr = data.toNativeUtf8(allocator: arena);
      final formatPtr = format.value.toNativeUtf8(allocator: arena);
      final basePtr = baseUri != null
          ? baseUri.toNativeUtf8(allocator: arena)
          : nullptr;
      final graphPtr = graphName != null
          ? graphName.toNativeUtf8(allocator: arena)
          : nullptr;

      final resPtr = _storeLoad(_ptr, dataPtr, 0, formatPtr, basePtr, graphPtr);
      if (resPtr.address == 0) {
        throw const RdfParseException(
          'Load operation failed to return a result.',
        );
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw RdfParseException(decoded['message'] as String);
        }
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Loads RDF data from a local file path into this store.
  ///
  /// Loads the RDF file at [filePath] using the specified [format].
  /// Optionally uses [baseUri] to resolve relative IRIs and [graphName] as the target graph IRI.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws a [StoreReadOnlyException] if attempting to write to a read-only store.
  /// Throws an [RdfParseException] if loading or parsing fails.
  void loadFile(
    String filePath, {
    required RdfFormat format,
    String? baseUri,
    String? graphName,
  }) {
    if (_ptr.address == 0) throw const StoreClosedException();
    if (readOnly) throw const StoreReadOnlyException();
    using((Arena arena) {
      final pathPtr = filePath.toNativeUtf8(allocator: arena);
      final formatPtr = format.value.toNativeUtf8(allocator: arena);
      final basePtr = baseUri != null
          ? baseUri.toNativeUtf8(allocator: arena)
          : nullptr;
      final graphPtr = graphName != null
          ? graphName.toNativeUtf8(allocator: arena)
          : nullptr;

      final resPtr = _storeLoad(_ptr, pathPtr, 1, formatPtr, basePtr, graphPtr);
      if (resPtr.address == 0) {
        throw const RdfParseException(
          'Load operation failed to return a result.',
        );
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw RdfParseException(decoded['message'] as String);
        }
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Dumps the contents of this store as a serialized string.
  ///
  /// Serializes either the entire store or a specific [graphName] using the specified [format].
  ///
  /// Returns the serialized RDF string.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  /// Throws an [RdfParseException] if serialization fails.
  String dump({required RdfFormat format, String? graphName}) {
    if (_ptr.address == 0) throw const StoreClosedException();
    return using((Arena arena) {
      final formatPtr = format.value.toNativeUtf8(allocator: arena);
      final graphPtr = graphName != null
          ? graphName.toNativeUtf8(allocator: arena)
          : nullptr;

      final resPtr = _storeDump(_ptr, formatPtr, graphPtr);
      if (resPtr.address == 0) {
        throw const RdfParseException(
          'Dump operation failed to return a result.',
        );
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw RdfParseException(decoded['message'] as String);
        }
        return decoded['result'] as String;
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// The number of quads or triples in this store.
  int get length {
    if (_ptr.address == 0) throw const StoreClosedException();
    return _storeLen(_ptr);
  }

  /// Returns all quads matching the given pattern.
  ///
  /// Setting any of the parameters [subject], [predicate], [object], or [graphName]
  /// to `null` acts as a wildcard matching any value.
  ///
  /// Returns the set of matched [Quad] objects.
  ///
  /// Throws a [StoreClosedException] if this store is closed.
  Set<Quad> quadsForPattern({
    Term? subject,
    NamedNode? predicate,
    Term? object,
    GraphName? graphName,
  }) {
    if (_ptr.address == 0) throw const StoreClosedException();
    if (subject != null) {
      if (subject is! NamedNode && subject is! BlankNode) {
        throw ArgumentError('Subject must be a NamedNode or BlankNode');
      }
    }

    return using((Arena arena) {
      final int sType;
      final Pointer<Utf8> sVal;
      if (subject == null) {
        sType = 0;
        sVal = nullptr;
      } else if (subject is NamedNode) {
        sType = 1;
        sVal = subject.value.toNativeUtf8(allocator: arena);
      } else if (subject is BlankNode) {
        sType = 2;
        sVal = subject.value.toNativeUtf8(allocator: arena);
      } else {
        throw ArgumentError('Unsupported subject type: ${subject.runtimeType}');
      }

      final pVal = predicate != null
          ? predicate.value.toNativeUtf8(allocator: arena)
          : nullptr;

      final int oType;
      final Pointer<Utf8> oVal;
      final Pointer<Utf8> oLang;
      final Pointer<Utf8> oDatatype;
      if (object == null) {
        oType = 0;
        oVal = nullptr;
        oLang = nullptr;
        oDatatype = nullptr;
      } else if (object is NamedNode) {
        oType = 1;
        oVal = object.value.toNativeUtf8(allocator: arena);
        oLang = nullptr;
        oDatatype = nullptr;
      } else if (object is BlankNode) {
        oType = 2;
        oVal = object.value.toNativeUtf8(allocator: arena);
        oLang = nullptr;
        oDatatype = nullptr;
      } else if (object is Literal) {
        oType = 3;
        oVal = object.value.toNativeUtf8(allocator: arena);
        oLang = object.language != null
            ? object.language!.toNativeUtf8(allocator: arena)
            : nullptr;
        oDatatype = object.language == null
            ? object.datatype.value.toNativeUtf8(allocator: arena)
            : nullptr;
      } else if (object is Triple) {
        oType = 4;
        oVal = object.value.toNativeUtf8(allocator: arena);
        oLang = nullptr;
        oDatatype = nullptr;
      } else {
        throw ArgumentError('Unsupported object type: ${object.runtimeType}');
      }

      final int gType;
      final Pointer<Utf8> gVal;
      if (graphName == null) {
        gType = -1;
        gVal = nullptr;
      } else if (graphName is DefaultGraph) {
        gType = 0;
        gVal = nullptr;
      } else if (graphName is NamedGraph) {
        gType = 1;
        gVal = graphName.name.value.toNativeUtf8(allocator: arena);
      } else {
        throw ArgumentError(
          'Unsupported graph name type: ${graphName.runtimeType}',
        );
      }

      final resPtr = _storeQuadsForPattern(
        _ptr,
        sType,
        sVal,
        pVal,
        oType,
        oVal,
        oLang,
        oDatatype,
        gType,
        gVal,
      );

      if (resPtr.address == 0) {
        throw const RdfParseException(
          'Lookup operation failed to return a result.',
        );
      }

      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw RdfParseException(decoded['message'] as String);
        }

        final quadsList = decoded['quads'] as List;
        return quadsList.map((q) {
          final qMap = q as Map<String, dynamic>;
          final s = parseTermFromJson(qMap['subject'] as Map<String, dynamic>);
          final p =
              parseTermFromJson(qMap['predicate'] as Map<String, dynamic>)
                  as NamedNode;
          final o = parseTermFromJson(qMap['object'] as Map<String, dynamic>);
          final gJson = qMap['graph'] as Map<String, dynamic>;
          final GraphName g;
          if (gJson['type'] == 'default') {
            g = const DefaultGraph();
          } else if (gJson['type'] == 'uri') {
            g = NamedGraph(NamedNode(gJson['value'] as String));
          } else if (gJson['type'] == 'bnode') {
            g = NamedGraph(NamedNode('_:${gJson['value'] as String}'));
          } else {
            g = const DefaultGraph();
          }
          return Quad(s, p, o, g);
        }).toSet();
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Frees the underlying Rust Store object and releases its native memory.
  void close() {
    if (_ptr.address != 0) {
      _finalizer.detach(this);
      _storeFree(_ptr);
      _ptr = nullptr;
    }
  }
}

/// A serialized RDF quad representation for FFI boundaries.
///
/// This class holds raw native pointers allocated in an [Arena] for
/// passing quad components to FFI functions.
class _SerializedQuad {
  /// The FFI type representation code of the subject.
  final int sType;

  /// The UTF-8 string pointer of the subject value.
  final Pointer<Utf8> sVal;

  /// The UTF-8 string pointer of the predicate IRI.
  final Pointer<Utf8> pVal;

  /// The FFI type representation code of the object.
  final int oType;

  /// The UTF-8 string pointer of the object value.
  final Pointer<Utf8> oVal;

  /// The UTF-8 string pointer of the object language tag, or null pointer if none.
  final Pointer<Utf8> oLang;

  /// The UTF-8 string pointer of the object datatype IRI, or null pointer if none.
  final Pointer<Utf8> oDatatype;

  /// The FFI type representation code of the graph name.
  final int gType;

  /// The UTF-8 string pointer of the graph name IRI, or null pointer if none.
  final Pointer<Utf8> gVal;

  /// Creates a [_SerializedQuad] with the specified fields.
  _SerializedQuad(
    this.sType,
    this.sVal,
    this.pVal,
    this.oType,
    this.oVal,
    this.oLang,
    this.oDatatype,
    this.gType,
    this.gVal,
  );
}

/// The serialized [_SerializedQuad] containing FFI pointers allocated in [arena].
///
/// Throws an [ArgumentError] if the [subject], [object], or [graphName] contains
/// an unsupported term type.
_SerializedQuad _serializeQuad(
  Term subject,
  NamedNode predicate,
  Term object,
  GraphName graphName,
  Arena arena,
) {
  final int sType;
  if (subject is NamedNode) {
    sType = 1;
  } else if (subject is BlankNode) {
    sType = 2;
  } else {
    throw ArgumentError('Subject must be a NamedNode or BlankNode');
  }

  final int oType;
  if (object is NamedNode) {
    oType = 1;
  } else if (object is BlankNode) {
    oType = 2;
  } else if (object is Literal) {
    oType = 3;
  } else if (object is Triple) {
    oType = 4;
  } else {
    throw ArgumentError('Unsupported object type: ${object.runtimeType}');
  }

  final int gType;
  if (graphName is DefaultGraph) {
    gType = 0;
  } else if (graphName is NamedGraph) {
    gType = 1;
  } else {
    throw ArgumentError(
      'Unsupported graph name type: ${graphName.runtimeType}',
    );
  }

  final sValPtr = subject.value.toNativeUtf8(allocator: arena);
  final pValPtr = predicate.value.toNativeUtf8(allocator: arena);
  final oValPtr = object.value.toNativeUtf8(allocator: arena);

  final Pointer<Utf8> oLangPtr;
  final Pointer<Utf8> oDatatypePtr;
  if (object is Literal) {
    oLangPtr = object.language != null
        ? object.language!.toNativeUtf8(allocator: arena)
        : nullptr;
    oDatatypePtr = object.datatype.value.toNativeUtf8(allocator: arena);
  } else {
    oLangPtr = nullptr;
    oDatatypePtr = nullptr;
  }

  final Pointer<Utf8> gValPtr;
  if (graphName is NamedGraph) {
    gValPtr = graphName.name.value.toNativeUtf8(allocator: arena);
  } else {
    gValPtr = nullptr;
  }

  return _SerializedQuad(
    sType,
    sValPtr,
    pValPtr,
    oType,
    oValPtr,
    oLangPtr,
    oDatatypePtr,
    gType,
    gValPtr,
  );
}
