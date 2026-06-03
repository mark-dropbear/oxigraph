import 'dart:convert';
import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:path/path.dart' as p;
import 'src/model.dart';

export 'src/model.dart';

/// Supported RDF serialization and dataset formats.
enum RdfFormat {
  /// [N3](https://w3c.github.io/N3/spec/) format.
  n3('n3'),

  /// [N-Quads](https://www.w3.org/TR/n-quads/) dataset format.
  nQuads('nquads'),

  /// [N-Triples](https://www.w3.org/TR/n-triples/) graph format.
  nTriples('ntriples'),

  /// [RDF/XML](https://www.w3.org/TR/rdf-syntax-grammar/) graph format.
  rdfXml('rdfxml'),

  /// [TriG](https://www.w3.org/TR/trig/) dataset format.
  trig('trig'),

  /// [Turtle](https://www.w3.org/TR/turtle/) graph format.
  turtle('turtle'),

  /// [JSON-LD](https://www.w3.org/TR/json-ld/) dataset format.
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
    )>(symbol: 'oxigraph_store_insert')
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
    )>(symbol: 'oxigraph_store_contains')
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
    )>(symbol: 'oxigraph_store_remove')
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

@Native<Pointer<Void> Function(Pointer<Utf8>)>(symbol: 'oxigraph_store_open_read_only')
external Pointer<Void> _storeOpenReadOnly(Pointer<Utf8> path);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>(
    symbol: 'oxigraph_store_query')
external Pointer<Utf8> _storeQuery(Pointer<Void> store, Pointer<Utf8> query);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)>(
    symbol: 'oxigraph_store_update')
external Pointer<Utf8> _storeUpdate(Pointer<Void> store, Pointer<Utf8> update);

@Native<
    Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Int32, Pointer<Utf8>,
        Pointer<Utf8>, Pointer<Utf8>)>(symbol: 'oxigraph_store_load')
external Pointer<Utf8> _storeLoad(
  Pointer<Void> store,
  Pointer<Utf8> dataOrPath,
  int isFile,
  Pointer<Utf8> format,
  Pointer<Utf8> baseIri,
  Pointer<Utf8> graphName,
);

@Native<Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>)>(
    symbol: 'oxigraph_store_dump')
external Pointer<Utf8> _storeDump(
  Pointer<Void> store,
  Pointer<Utf8> format,
  Pointer<Utf8> graphName,
);

@Native<Void Function(Pointer<Utf8>)>(symbol: 'oxigraph_free_string')
external void _freeString(Pointer<Utf8> ptr);

@Native<Uint64 Function(Pointer<Void>)>(symbol: 'oxigraph_store_len')
external int _storeLen(Pointer<Void> store);

/// A Dart wrapper around the Rust Oxigraph Store.
class Store {
  Pointer<Void> _ptr;

  /// Whether the store is read-only.
  final bool readOnly;

  Store._internal(this._ptr, {required this.readOnly});

  /// Creates a new Oxigraph Store.
  ///
  /// If [directory] is provided and it represents a local file system, the database is persisted on disk.
  /// Otherwise, a temporary in-memory database is created.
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

  /// Opens an existing Oxigraph Store in read-only mode from disk.
  ///
  /// [directory] must represent a directory on a local file system.
  factory Store.readOnly(Directory directory) {
    if (directory.fileSystem is! LocalFileSystem) {
      throw ArgumentError('Read-only stores are not supported on virtual filesystems.');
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

  /// Inserts a quad/triple into the store.
  ///
  /// Subject [subject] must be a [NamedNode] or [BlankNode].
  /// Predicate [predicate] must be a [NamedNode].
  /// Object [object] can be a [NamedNode], [BlankNode], or [Literal].
  /// Optional [graphName] defaults to [DefaultGraph].
  void insert(
    Term subject,
    NamedNode predicate,
    Term object, [
    GraphName graphName = const DefaultGraph(),
  ]) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    if (readOnly) throw StateError('Cannot modify a read-only store');
    using((Arena arena) {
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
        throw ArgumentError('Unsupported graph name type: ${graphName.runtimeType}');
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

      final res = _storeInsert(
        _ptr,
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
      if (res != 0) {
        throw ArgumentError('Failed to insert quad (error code $res).');
      }
    });
  }

  /// Checks if the store contains a matching triple/quad.
  bool contains(
    Term subject,
    NamedNode predicate,
    Term object, [
    GraphName graphName = const DefaultGraph(),
  ]) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    return using((Arena arena) {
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
        throw ArgumentError('Unsupported graph name type: ${graphName.runtimeType}');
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

      final res = _storeContains(
        _ptr,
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
      return res == 1;
    });
  }

  /// Removes a quad/triple from the store.
  ///
  /// Subject [subject] must be a [NamedNode] or [BlankNode].
  /// Predicate [predicate] must be a [NamedNode].
  /// Object [object] can be a [NamedNode], [BlankNode], or [Literal].
  /// Optional [graphName] defaults to [DefaultGraph].
  void remove(
    Term subject,
    NamedNode predicate,
    Term object, [
    GraphName graphName = const DefaultGraph(),
  ]) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    if (readOnly) throw StateError('Cannot modify a read-only store');
    using((Arena arena) {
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
        throw ArgumentError('Unsupported graph name type: ${graphName.runtimeType}');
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

      final res = _storeRemove(
        _ptr,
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
      if (res != 0) {
        throw ArgumentError('Failed to remove quad (error code $res).');
      }
    });
  }

  /// Convenience wrapper to insert a [Quad].
  void add(Quad quad) => insert(quad.subject, quad.predicate, quad.object, quad.graphName);

  /// Convenience wrapper to remove a [Quad].
  void delete(Quad quad) => remove(quad.subject, quad.predicate, quad.object, quad.graphName);

  /// Convenience wrapper to check if a [Quad] exists in the store.
  bool containsQuad(Quad quad) => contains(quad.subject, quad.predicate, quad.object, quad.graphName);

  /// Evaluates a SPARQL 1.1 query.
  ///
  /// Returns a map representing the query results:
  /// - `type`: Either `'solutions'` (for SELECT), `'boolean'` (for ASK), or `'graph'` (for CONSTRUCT/DESCRIBE).
  /// - `result`: A JSON string of solutions or boolean value, or a string serialized in N-Triples for graphs.
  Map<String, dynamic> query(String query) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    return using((Arena arena) {
      final queryPtr = query.toNativeUtf8(allocator: arena);
      final resPtr = _storeQuery(_ptr, queryPtr);
      if (resPtr.address == 0) {
        throw StateError('Query execution failed to return a result.');
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw StateError(decoded['message'] as String);
        }
        return decoded;
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Evaluates a SPARQL 1.1 update.
  ///
  /// Throws a [StateError] if the update is invalid or fails to execute.
  void update(String update) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    if (readOnly) throw StateError('Cannot modify a read-only store');
    using((Arena arena) {
      final updatePtr = update.toNativeUtf8(allocator: arena);
      final resPtr = _storeUpdate(_ptr, updatePtr);
      if (resPtr.address == 0) {
        throw StateError('Update execution failed to return a result.');
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw StateError(decoded['message'] as String);
        }
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Loads RDF data from a string into the store.
  ///
  /// Throws a [StateError] if loading or parsing fails.
  void loadString(
    String data, {
    required RdfFormat format,
    String? baseUri,
    String? graphName,
  }) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    if (readOnly) throw StateError('Cannot modify a read-only store');
    using((Arena arena) {
      final dataPtr = data.toNativeUtf8(allocator: arena);
      final formatPtr = format.value.toNativeUtf8(allocator: arena);
      final basePtr = baseUri != null ? baseUri.toNativeUtf8(allocator: arena) : nullptr;
      final graphPtr = graphName != null ? graphName.toNativeUtf8(allocator: arena) : nullptr;

      final resPtr = _storeLoad(_ptr, dataPtr, 0, formatPtr, basePtr, graphPtr);
      if (resPtr.address == 0) {
        throw StateError('Load operation failed to return a result.');
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw StateError(decoded['message'] as String);
        }
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Loads RDF data from a local file path into the store.
  ///
  /// Throws a [StateError] if loading or parsing fails.
  void loadFile(
    String filePath, {
    required RdfFormat format,
    String? baseUri,
    String? graphName,
  }) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    if (readOnly) throw StateError('Cannot modify a read-only store');
    using((Arena arena) {
      final pathPtr = filePath.toNativeUtf8(allocator: arena);
      final formatPtr = format.value.toNativeUtf8(allocator: arena);
      final basePtr = baseUri != null ? baseUri.toNativeUtf8(allocator: arena) : nullptr;
      final graphPtr = graphName != null ? graphName.toNativeUtf8(allocator: arena) : nullptr;

      final resPtr = _storeLoad(_ptr, pathPtr, 1, formatPtr, basePtr, graphPtr);
      if (resPtr.address == 0) {
        throw StateError('Load operation failed to return a result.');
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw StateError(decoded['message'] as String);
        }
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Dumps the store contents (or a specific graph) as a serialized string.
  ///
  /// Throws a [StateError] if serialization fails.
  String dump({
    required RdfFormat format,
    String? graphName,
  }) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    return using((Arena arena) {
      final formatPtr = format.value.toNativeUtf8(allocator: arena);
      final graphPtr = graphName != null ? graphName.toNativeUtf8(allocator: arena) : nullptr;

      final resPtr = _storeDump(_ptr, formatPtr, graphPtr);
      if (resPtr.address == 0) {
        throw StateError('Dump operation failed to return a result.');
      }
      try {
        final resStr = resPtr.toDartString();
        final decoded = jsonDecode(resStr) as Map<String, dynamic>;
        if (decoded['type'] == 'error') {
          throw StateError(decoded['message'] as String);
        }
        return decoded['result'] as String;
      } finally {
        _freeString(resPtr);
      }
    });
  }

  /// Returns the number of quads/triples in the store.
  int get length {
    if (_ptr.address == 0) throw StateError('Store is closed');
    return _storeLen(_ptr);
  }

  /// Frees the underlying Rust Store object.
  void close() {
    if (_ptr.address != 0) {
      _storeFree(_ptr);
      _ptr = nullptr;
    }
  }
}

