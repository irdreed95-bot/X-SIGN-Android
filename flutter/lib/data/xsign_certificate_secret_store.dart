import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class XSignSecureKeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyValueStore implements XSignSecureKeyValueStore {
  FlutterSecureKeyValueStore({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage;

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Stores certificate passwords outside ordinary app preferences. Android
/// uses the platform-backed encrypted storage implementation.
class XSignCertificateSecretStore {
  XSignCertificateSecretStore(this.storage);

  static const _prefix = 'xsign.certificate.password.v1.';
  final XSignSecureKeyValueStore storage;

  String _key(String uuid) {
    final value = uuid.trim();
    if (value.isEmpty ||
        value.length > 128 ||
        value.contains(RegExp(r'[\u0000-\u001F]'))) {
      throw ArgumentError.value(uuid, 'uuid', 'Invalid certificate identifier.');
    }
    return _prefix + value;
  }

  Future<void> save(String uuid, String password) async {
    await storage.write(_key(uuid), password);
  }

  Future<String> read(String uuid) async {
    final value = await storage.read(_key(uuid));
    if (value == null) {
      throw StateError('Certificate password is not available in secure storage.');
    }
    return value;
  }

  Future<void> delete(String uuid) async {
    await storage.delete(_key(uuid));
  }
}
