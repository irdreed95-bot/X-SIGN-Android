import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/library_models.dart';

/// JSON-backed library persistence matching the original Core Data records.
/// Certificate secrets are intentionally not part of these records.
class XSignLibraryStore {
  XSignLibraryStore(this.preferences);

  static const _importedKey = 'xsign.flutter.library.imported.v1';
  static const _signedKey = 'xsign.flutter.library.signed.v1';
  static const _certificatesKey = 'xsign.flutter.library.certificates.v1';
  static const _sourceMetadataKey = 'xsign.flutter.library.sourceMetadata.v1';

  final SharedPreferences preferences;

  Future<List<T>> _read<T>(
    String key,
    T Function(Map<String, dynamic>) decode,
  ) async {
    final raw = preferences.getString(key);
    if (raw == null) return const [];
    try {
      final value = jsonDecode(raw);
      if (value is! List) return const [];
      final result = <T>[];
      for (final item in value.whereType<Map>()) {
        try {
          result.add(decode(Map<String, dynamic>.from(item)));
        } on FormatException {
          // Ignore a malformed record without discarding the other valid rows.
        } on TypeError {
          // Older versions may have incomplete optional metadata.
        }
      }
      return result;
    } on FormatException {
      return const [];
    }
  }

  Future<void> _write<T>(
    String key,
    List<T> values,
    Map<String, dynamic> Function(T) encode,
  ) async {
    await preferences.setString(
      key,
      jsonEncode(values.map(encode).toList(growable: false)),
    );
  }

  Future<List<XSignImportedAppRecord>> importedApps() =>
      _read(_importedKey, XSignImportedAppRecord.fromJson);

  Future<List<XSignSignedAppRecord>> signedApps() =>
      _read(_signedKey, XSignSignedAppRecord.fromJson);

  Future<List<XSignCertificateRecord>> certificates() =>
      _read(_certificatesKey, XSignCertificateRecord.fromJson);

  Future<List<XSignAppSourceMetadataRecord>> allSourceMetadata() =>
      _read(_sourceMetadataKey, XSignAppSourceMetadataRecord.fromJson);

  Future<void> addImported(XSignImportedAppRecord record) async {
    final rows = await importedApps();
    if (rows.any((item) => item.uuid == record.uuid)) {
      throw const FormatException('هذا التطبيق المستورد موجود مسبقاً.');
    }
    await _write(_importedKey, [...rows, record], (item) => item.toJson());
  }

  Future<void> deleteImported(String uuid) async {
    final rows = await importedApps();
    await _write(
      _importedKey,
      rows.where((item) => item.uuid != uuid).toList(growable: false),
      (item) => item.toJson(),
    );
    await deleteSourceMetadata(uuid);
  }

  Future<void> addSigned(XSignSignedAppRecord record) async {
    final rows = await signedApps();
    if (rows.any((item) => item.uuid == record.uuid)) {
      throw const FormatException('هذه النسخة الموقّعة موجودة مسبقاً.');
    }
    await _write(_signedKey, [...rows, record], (item) => item.toJson());
  }

  Future<void> deleteSigned(String uuid) async {
    final rows = await signedApps();
    await _write(
      _signedKey,
      rows.where((item) => item.uuid != uuid).toList(growable: false),
      (item) => item.toJson(),
    );
    await deleteSourceMetadata(uuid);
  }

  Future<void> addCertificate(XSignCertificateRecord record) async {
    final rows = await certificates();
    if (rows.any((item) => item.uuid == record.uuid)) {
      throw const FormatException('هذه الشهادة مضافة مسبقاً.');
    }
    await _write(
      _certificatesKey,
      [...rows, record],
      (item) => item.toJson(),
    );
  }

  Future<void> updateCertificate(XSignCertificateRecord record) async {
    final rows = await certificates();
    final index = rows.indexWhere((item) => item.uuid == record.uuid);
    if (index < 0) throw const FormatException('الشهادة غير موجودة.');
    final updated = [...rows]..[index] = record;
    await _write(_certificatesKey, updated, (item) => item.toJson());
  }

  Future<void> deleteCertificate(String uuid) async {
    final certs = await certificates();
    await _write(
      _certificatesKey,
      certs.where((item) => item.uuid != uuid).toList(growable: false),
      (item) => item.toJson(),
    );
    final signed = await signedApps();
    final updated = signed
        .map((item) => item.certificateId == uuid
            ? XSignSignedAppRecord(
                uuid: item.uuid,
                date: item.date,
                identifier: item.identifier,
                name: item.name,
                version: item.version,
                source: item.source,
                icon: item.icon,
              )
            : item)
        .toList(growable: false);
    await _write(_signedKey, updated, (item) => item.toJson());
  }

  Future<void> upsertSourceMetadata(
    XSignAppSourceMetadataRecord record,
  ) async {
    final rows = await allSourceMetadata();
    final index = rows.indexWhere((item) => item.appUuid == record.appUuid);
    final updated = [...rows];
    if (index < 0) {
      updated.add(record);
    } else {
      updated[index] = record;
    }
    await _write(
      _sourceMetadataKey,
      updated,
      (item) => item.toJson(),
    );
  }

  Future<XSignAppSourceMetadataRecord?> sourceMetadata(String appUuid) async {
    final rows = await allSourceMetadata();
    for (final row in rows) {
      if (row.appUuid == appUuid) return row;
    }
    return null;
  }

  Future<void> deleteSourceMetadata(String appUuid) async {
    final rows = await allSourceMetadata();
    await _write(
      _sourceMetadataKey,
      rows.where((item) => item.appUuid != appUuid).toList(growable: false),
      (item) => item.toJson(),
    );
  }
}
