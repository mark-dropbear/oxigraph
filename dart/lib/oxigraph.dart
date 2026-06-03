import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:path/path.dart' as p;

// FFI signatures linked to the native library
@Native<Pointer<Void> Function()>(symbol: 'oxigraph_store_new')
external Pointer<Void> _storeNew();

@Native<Void Function(Pointer<Void>)>(symbol: 'oxigraph_store_free')
external void _storeFree(Pointer<Void> store);

@Native<Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>)>(
    symbol: 'oxigraph_store_insert')
external int _storeInsert(
  Pointer<Void> store,
  Pointer<Utf8> s,
  Pointer<Utf8> p,
  Pointer<Utf8> o,
);

@Native<Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>)>(
    symbol: 'oxigraph_store_contains')
external int _storeContains(
  Pointer<Void> store,
  Pointer<Utf8> s,
  Pointer<Utf8> p,
  Pointer<Utf8> o,
);

@Native<Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>)>(
    symbol: 'oxigraph_store_remove')
external int _storeRemove(
  Pointer<Void> store,
  Pointer<Utf8> s,
  Pointer<Utf8> p,
  Pointer<Utf8> o,
);

@Native<Pointer<Void> Function(Pointer<Utf8>)>(symbol: 'oxigraph_store_open')
external Pointer<Void> _storeOpen(Pointer<Utf8> path);

@Native<Uint64 Function(Pointer<Void>)>(symbol: 'oxigraph_store_len')
external int _storeLen(Pointer<Void> store);

/// A Dart wrapper around the Rust Oxigraph Store.
class Store {
  Pointer<Void> _ptr;

  /// Creates a new Oxigraph Store.
  ///
  /// If [directory] is provided and it represents a local file system, the database is persisted on disk.
  /// Otherwise, a temporary in-memory database is created.
  Store([Directory? directory]) : _ptr = nullptr {
    String? localPath;
    if (directory != null) {
      if (directory.fileSystem is LocalFileSystem) {
        localPath = directory.path;
      } else {
        // Fall back to in-memory store for virtual filesystems (e.g. MemoryFileSystem)
        _ptr = _storeNew();
      }
    }

    if (_ptr == nullptr && localPath != null) {
      final absolutePath = p.absolute(localPath);
      final pathPtr = absolutePath.toNativeUtf8();
      try {
        _ptr = _storeOpen(pathPtr);
      } finally {
        malloc.free(pathPtr);
      }
    } else if (_ptr == nullptr) {
      _ptr = _storeNew();
    }

    if (_ptr.address == 0) {
      throw StateError('Failed to create/open Oxigraph store');
    }
  }

  /// Inserts a quad/triple into the default graph.
  /// Subject [s] and predicate [p] must be valid NamedNode URIs (e.g. "http://example.com").
  /// Object [o] can be a valid NamedNode URI or a literal string.
  void insert(String s, String p, String o) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    final sPtr = s.toNativeUtf8();
    final pPtr = p.toNativeUtf8();
    final oPtr = o.toNativeUtf8();
    try {
      final res = _storeInsert(_ptr, sPtr, pPtr, oPtr);
      if (res != 0) {
        throw ArgumentError(
            'Failed to insert triple (error code $res). Ensure subject and predicate are valid URIs.');
      }
    } finally {
      malloc.free(sPtr);
      malloc.free(pPtr);
      malloc.free(oPtr);
    }
  }

  /// Checks if the store contains a matching triple/quad.
  bool contains(String s, String p, String o) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    final sPtr = s.toNativeUtf8();
    final pPtr = p.toNativeUtf8();
    final oPtr = o.toNativeUtf8();
    try {
      final res = _storeContains(_ptr, sPtr, pPtr, oPtr);
      return res == 1;
    } finally {
      malloc.free(sPtr);
      malloc.free(pPtr);
      malloc.free(oPtr);
    }
  }

  /// Removes a quad/triple from the default graph.
  /// Subject [s] and predicate [p] must be valid NamedNode URIs (e.g. "http://example.com").
  /// Object [o] can be a valid NamedNode URI or a literal string.
  void remove(String s, String p, String o) {
    if (_ptr.address == 0) throw StateError('Store is closed');
    final sPtr = s.toNativeUtf8();
    final pPtr = p.toNativeUtf8();
    final oPtr = o.toNativeUtf8();
    try {
      final res = _storeRemove(_ptr, sPtr, pPtr, oPtr);
      if (res != 0) {
        throw ArgumentError(
            'Failed to remove triple (error code $res). Ensure subject and predicate are valid URIs.');
      }
    } finally {
      malloc.free(sPtr);
      malloc.free(pPtr);
      malloc.free(oPtr);
    }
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
