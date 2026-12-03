import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

/// Minimal key-value seam over [FlutterSecureStorage] so key-lifecycle logic
/// can be verified deterministically in tests without platform channels.
abstract class ISecureKeyValueStore {
  Future<String?> read({required String key});

  Future<void> write({required String key, required String value});
}

@LazySingleton(as: ISecureKeyValueStore)
class FlutterSecureKeyValueStoreImpl implements ISecureKeyValueStore {
  FlutterSecureKeyValueStoreImpl(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);
}
