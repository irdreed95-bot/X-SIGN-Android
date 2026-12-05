import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/data/xsign_certificate_secret_store.dart';

class _MemorySecureStore implements XSignSecureKeyValueStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  test('stores certificate passwords separately from ordinary metadata', () async {
    final secureStorage = _MemorySecureStore();
    final store = XSignCertificateSecretStore(secureStorage);
    await store.save('cert-uuid', 'test-password');
    expect(await store.read('cert-uuid'), 'test-password');
    expect(secureStorage.values.keys.single,
        startsWith('xsign.certificate.password.v1.'));
    await store.delete('cert-uuid');
    expect(secureStorage.values, isEmpty);
    await expectLater(
      store.read('cert-uuid'),
      throwsA(isA<StateError>()),
    );
  });

  test('rejects invalid certificate identifiers', () async {
    final store = XSignCertificateSecretStore(_MemorySecureStore());
    await expectLater(
      store.save('', 'password'),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      store.read('bad\nkey'),
      throwsA(isA<ArgumentError>()),
    );
  });
}
