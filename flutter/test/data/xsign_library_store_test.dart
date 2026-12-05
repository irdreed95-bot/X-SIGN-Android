import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_sign/data/xsign_library_store.dart';
import 'package:x_sign/domain/library_models.dart';

void main() {
  late XSignLibraryStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = XSignLibraryStore(await SharedPreferences.getInstance());
  });

  test('persists imported and signed records and removes their provenance', () async {
    final imported = XSignImportedAppRecord(
      uuid: 'import-1',
      date: DateTime.utc(2026, 1, 1),
      identifier: 'com.example.app',
      name: 'Example',
      version: '1.0',
    );
    await store.addImported(imported);
    expect((await store.importedApps()).single.uuid, 'import-1');

    final signed = XSignSignedAppRecord(
      uuid: 'signed-1',
      date: DateTime.utc(2026, 1, 2),
      identifier: 'com.example.app',
      name: 'Example',
      version: '1.0',
      certificateId: 'cert-1',
    );
    await store.addSigned(signed);
    expect((await store.signedApps()).single.certificateId, 'cert-1');
    await store.deleteSigned('signed-1');
    expect(await store.signedApps(), isEmpty);
  });

  test('certificate deletion nullifies signed-app relationship', () async {
    await store.addCertificate(XSignCertificateRecord(
      uuid: 'cert-1',
      date: DateTime.utc(2026, 1, 1),
      expiration: DateTime.utc(2027, 1, 1),
      ppqCheck: false,
    ));
    await store.addSigned(XSignSignedAppRecord(
      uuid: 'signed-1',
      date: DateTime.utc(2026, 1, 2),
      identifier: 'com.example.app',
      name: 'Example',
      version: '1.0',
      certificateId: 'cert-1',
    ));
    await store.deleteCertificate('cert-1');
    expect(await store.certificates(), isEmpty);
    expect((await store.signedApps()).single.certificateId, isNull);
  });

  test('upserts and deletes source provenance', () async {
    final metadata = XSignAppSourceMetadataRecord(
      appUuid: 'import-1',
      appKind: 'imported',
      sourceRepositoryUrl: Uri.parse('https://catalog.example'),
      sourceAppIdentifier: 'catalog.app',
      sourceVersionId: 'sha256:version',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    await store.upsertSourceMetadata(metadata);
    expect((await store.sourceMetadata('import-1'))?.sourceVersionId,
        'sha256:version');
    await store.deleteImported('import-1');
    expect(await store.sourceMetadata('import-1'), isNull);
  });
}
