import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/domain/library_models.dart';

void main() {
  test('round-trips imported and signed app metadata', () {
    final imported = XSignImportedAppRecord(
      uuid: 'import-1',
      date: DateTime.utc(2026, 12, 1),
      identifier: 'com.example.app',
      name: 'Example',
      version: '1.2',
      source: Uri.parse('https://catalog.example/apps'),
      icon: 'https://cdn.example/icon.png',
      localFilePath: '/private/XSignPrivate/Unsigned/a.ipa',
      originalFileName: 'Example.ipa',
    );
    expect(
      XSignImportedAppRecord.fromJson(imported.toJson()).identifier,
      'com.example.app',
    );
    final decodedImported = XSignImportedAppRecord.fromJson(imported.toJson());
    expect(decodedImported.localFilePath, '/private/XSignPrivate/Unsigned/a.ipa');
    expect(decodedImported.originalFileName, 'Example.ipa');

    final signed = XSignSignedAppRecord(
      uuid: 'signed-1',
      date: DateTime.utc(2026, 12, 2),
      identifier: 'com.example.app',
      name: 'Example signed',
      version: '1.2',
      certificateId: 'cert-1',
    );
    expect(
      XSignSignedAppRecord.fromJson(signed.toJson()).certificateId,
      'cert-1',
    );
  });

  test('certificate model preserves metadata but never stores passwords', () {
    final record = XSignCertificateRecord(
      uuid: 'cert-1',
      date: DateTime.utc(2026, 1, 1),
      expiration: DateTime.utc(2027, 1, 1),
      ppqCheck: true,
      nickname: 'Main',
      isDefault: true,
    );
    final json = record.toJson();
    expect(json, isNot(contains('password')));
    expect(
      XSignCertificateRecord.fromJson(json).ppqCheck,
      isTrue,
    );
  });

  test('source metadata retains the origin and version fingerprint', () {
    final metadata = XSignAppSourceMetadataRecord(
      appUuid: 'import-1',
      appKind: 'imported',
      sourceRepositoryUrl: Uri.parse('https://catalog.example'),
      sourceAppIdentifier: 'catalog.app.1',
      sourceVersionId: 'sha256:abc123',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
      sourceAppName: 'Example',
      sourceAppVersion: '3.0',
    );
    final decoded = XSignAppSourceMetadataRecord.fromJson(metadata.toJson());
    expect(decoded.sourceVersionId, 'sha256:abc123');
    expect(decoded.sourceAppVersion, '3.0');
  });
}
