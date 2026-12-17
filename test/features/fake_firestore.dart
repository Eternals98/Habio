// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart'
    show FieldValuePlatform;
import 'package:flutter_test/flutter_test.dart';

typedef Json = Map<String, dynamic>;

/// Firestore en memoria, solo con lo que usan los datasources.
class FakeFirestore extends Fake implements FirebaseFirestore {
  final docs = <String, Json>{};
  final batches = <List<(String, Json)>>[];

  /// Si no es null, falla cualquier guardado o transacción.
  Object? error;

  final _changes = StreamController<String>.broadcast(sync: true);
  Future<void>? _lastTransaction;

  void write(String path, Json data) {
    final doc = docs[path] ??= {};
    for (final MapEntry(:key, :value) in data.entries) {
      if (value is! FieldValue) {
        doc[key] = value;
        continue;
      }
      final delegate = FieldValuePlatform.getDelegate(value) as dynamic;
      final type = '${delegate.type}'.split('.').last;
      if (type == 'delete') {
        doc.remove(key);
        continue;
      }
      doc[key] = switch (type) {
        'arrayUnion' => {...?doc[key] as List?, ...delegate.value}.toList(),
        'incrementInteger' => (doc[key] ?? 0) + delegate.value,
        _ => throw UnimplementedError('${delegate.type}'),
      };
    }
    _changes.add(path);
  }

  @override
  CollectionReference<Json> collection(String path) => _Collection(this, path);

  @override
  WriteBatch batch() => _Batch(this);

  /// De una en una, como las que tocan los mismos documentos.
  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> handler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) {
    final result = (_lastTransaction ?? Future.value()).then((_) async {
      if (error != null) throw error!;
      final tx = _Transaction(this);
      final value = await handler(tx);
      for (final (path, data) in tx.writes) {
        write(path, data);
      }
      return value;
    });
    _lastTransaction = result.then((_) {}, onError: (_) {});
    return result;
  }
}

class _Collection extends Fake implements CollectionReference<Json> {
  final FakeFirestore db;
  @override
  final String path;
  _Collection(this.db, this.path);

  @override
  DocumentReference<Json> doc([String? id]) => _Doc(db, '$path/$id');

  bool _isChild(String docPath) =>
      docPath.startsWith('$path/') &&
      !docPath.substring(path.length + 1).contains('/');

  @override
  Stream<QuerySnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) async* {
    QuerySnapshot<Json> snapshot() => _QuerySnapshot([
      for (final MapEntry(:key, :value) in db.docs.entries)
        if (_isChild(key)) _QueryDoc(key.split('/').last, value),
    ]);
    yield snapshot();
    yield* db._changes.stream.where(_isChild).map((_) => snapshot());
  }
}

class _QuerySnapshot extends Fake implements QuerySnapshot<Json> {
  @override
  final List<QueryDocumentSnapshot<Json>> docs;
  _QuerySnapshot(this.docs);
}

class _QueryDoc extends Fake implements QueryDocumentSnapshot<Json> {
  @override
  final String id;
  final Json _data;
  _QueryDoc(this.id, this._data);

  @override
  Json data() => _data;
}

class _Doc extends Fake implements DocumentReference<Json> {
  final FakeFirestore db;
  @override
  final String path;
  _Doc(this.db, this.path);

  @override
  CollectionReference<Json> collection(String name) =>
      _Collection(db, '$path/$name');

  @override
  Future<void> set(Json data, [SetOptions? options]) async {
    expect(options?.merge, isTrue);
    db.write(path, data);
  }

  @override
  Future<void> update(Map<Object, Object?> data) async {
    expect(db.docs, contains(path));
    db.write(path, data.cast());
  }

  @override
  Stream<DocumentSnapshot<Json>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) async* {
    yield _Snapshot(db.docs[path]);
    yield* db._changes.stream
        .where((changed) => changed == path)
        .map((_) => _Snapshot(db.docs[path]));
  }
}

class _Snapshot extends Fake implements DocumentSnapshot<Json> {
  final Json? _data;
  _Snapshot(this._data);

  @override
  Json? data() => _data;

  @override
  bool get exists => _data != null;
}

class _Transaction extends Fake implements Transaction {
  final FakeFirestore db;
  final writes = <(String, Json)>[];
  _Transaction(this.db);

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> ref,
  ) async {
    expect(writes, isEmpty, reason: 'Firestore exige leer antes de escribir');
    return _Snapshot(db.docs[ref.path]) as DocumentSnapshot<T>;
  }

  @override
  Transaction update(DocumentReference ref, Json data) {
    expect(db.docs, contains(ref.path));
    writes.add((ref.path, data));
    return this;
  }

  @override
  Transaction set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    expect(options?.merge, isTrue);
    writes.add((ref.path, data as Json));
    return this;
  }
}

class _Batch extends Fake implements WriteBatch {
  final FakeFirestore db;
  final writes = <(String, Json)>[];
  _Batch(this.db);

  @override
  void update(DocumentReference ref, Json data) => writes.add((ref.path, data));

  @override
  void set<T>(DocumentReference<T> ref, T data, [SetOptions? options]) {
    expect(options?.merge, isTrue);
    writes.add((ref.path, data as Json));
  }

  @override
  Future<void> commit() async {
    if (db.error != null) throw db.error!;
    db.batches.add(writes);
    for (final (path, data) in writes) {
      db.write(path, data);
    }
  }
}
