class XSignImportedAppRecord {
  const XSignImportedAppRecord({
    required this.uuid,
    required this.date,
    required this.identifier,
    required this.name,
    required this.version,
    this.source,
    this.icon,
    this.localFilePath,
    this.originalFileName,
  });

  final String uuid;
  final DateTime date;
  final String identifier;
  final String name;
  final String version;
  final Uri? source;
  final String? icon;
  final String? localFilePath;
  final String? originalFileName;

  factory XSignImportedAppRecord.fromJson(Map<String, dynamic> json) {
    final uuid = json['uuid'];
    final date = DateTime.tryParse(json['date']?.toString() ?? '');
    final identifier = json['identifier'];
    final name = json['name'];
    final version = json['version'];
    if (uuid is! String ||
        date == null ||
        identifier is! String ||
        name is! String ||
        version is! String) {
      throw const FormatException('Invalid imported-app record.');
    }
    return XSignImportedAppRecord(
      uuid: uuid,
      date: date,
      identifier: identifier,
      name: name,
      version: version,
      source: _safeOptionalUri(json['source']),
      icon: json['icon'] as String?,
      localFilePath: json['localFilePath'] as String?,
      originalFileName: json['originalFileName'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'uuid': uuid,
        'date': date.toIso8601String(),
        'identifier': identifier,
        'name': name,
        'version': version,
        if (source != null) 'source': source.toString(),
        if (icon != null) 'icon': icon,
        if (localFilePath != null) 'localFilePath': localFilePath,
        if (originalFileName != null) 'originalFileName': originalFileName,
      };
}

class XSignSignedAppRecord extends XSignImportedAppRecord {
  const XSignSignedAppRecord({
    required super.uuid,
    required super.date,
    required super.identifier,
    required super.name,
    required super.version,
    super.source,
    super.icon,
    super.localFilePath,
    super.originalFileName,
    this.certificateId,
  });

  final String? certificateId;

  factory XSignSignedAppRecord.fromJson(Map<String, dynamic> json) {
    final base = XSignImportedAppRecord.fromJson(json);
    return XSignSignedAppRecord(
      uuid: base.uuid,
      date: base.date,
      identifier: base.identifier,
      name: base.name,
      version: base.version,
      source: base.source,
      icon: base.icon,
      localFilePath: base.localFilePath,
      originalFileName: base.originalFileName,
      certificateId: json['certificateId'] as String?,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        ...super.toJson(),
        if (certificateId != null) 'certificateId': certificateId,
      };
}

class XSignCertificateRecord {
  const XSignCertificateRecord({
    required this.uuid,
    required this.date,
    required this.expiration,
    required this.ppqCheck,
    this.nickname,
    this.isDefault = false,
    this.revoked = false,
  });

  final String uuid;
  final DateTime date;
  final DateTime expiration;
  final bool ppqCheck;
  final String? nickname;
  final bool isDefault;
  final bool revoked;

  factory XSignCertificateRecord.fromJson(Map<String, dynamic> json) {
    final uuid = json['uuid'];
    final date = DateTime.tryParse(json['date']?.toString() ?? '');
    final expiration = DateTime.tryParse(json['expiration']?.toString() ?? '');
    if (uuid is! String || date == null || expiration == null) {
      throw const FormatException('Invalid certificate record.');
    }
    return XSignCertificateRecord(
      uuid: uuid,
      date: date,
      expiration: expiration,
      ppqCheck: json['ppQCheck'] == true,
      nickname: json['nickname'] as String?,
      isDefault: json['isDefault'] == true,
      revoked: json['revoked'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'uuid': uuid,
        'date': date.toIso8601String(),
        'expiration': expiration.toIso8601String(),
        'ppQCheck': ppqCheck,
        'nickname': nickname,
        'isDefault': isDefault,
        'revoked': revoked,
      };

  bool get isExpired => !expiration.isAfter(DateTime.now());
  bool get isUsable => !revoked && !isExpired;
}

class XSignAppSourceMetadataRecord {
  const XSignAppSourceMetadataRecord({
    required this.appUuid,
    required this.appKind,
    required this.sourceRepositoryUrl,
    required this.sourceAppIdentifier,
    required this.sourceVersionId,
    required this.createdAt,
    required this.updatedAt,
    this.sourceRepositoryIdentifier,
    this.sourceRepositoryName,
    this.sourceAppName,
    this.sourceAppVersion,
    this.sourceAppVersionDate,
  });

  final String appUuid;
  final String appKind;
  final Uri sourceRepositoryUrl;
  final String sourceAppIdentifier;
  final String sourceVersionId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? sourceRepositoryIdentifier;
  final String? sourceRepositoryName;
  final String? sourceAppName;
  final String? sourceAppVersion;
  final DateTime? sourceAppVersionDate;

  factory XSignAppSourceMetadataRecord.fromJson(Map<String, dynamic> json) {
    final appUuid = json['appUUID'];
    final appKind = json['appKind'];
    final repository = _safeOptionalUri(json['sourceRepositoryURL']);
    final appId = json['sourceAppIdentifier'];
    final versionId = json['sourceVersionID'];
    final created = DateTime.tryParse(json['createdAt']?.toString() ?? '');
    final updated = DateTime.tryParse(json['updatedAt']?.toString() ?? '');
    if (appUuid is! String ||
        appKind is! String ||
        repository == null ||
        appId is! String ||
        versionId is! String ||
        created == null ||
        updated == null) {
      throw const FormatException('Invalid source-metadata record.');
    }
    return XSignAppSourceMetadataRecord(
      appUuid: appUuid,
      appKind: appKind,
      sourceRepositoryUrl: repository,
      sourceAppIdentifier: appId,
      sourceVersionId: versionId,
      createdAt: created,
      updatedAt: updated,
      sourceRepositoryIdentifier: json['sourceRepositoryIdentifier'] as String?,
      sourceRepositoryName: json['sourceRepositoryName'] as String?,
      sourceAppName: json['sourceAppName'] as String?,
      sourceAppVersion: json['sourceAppVersion'] as String?,
      sourceAppVersionDate: DateTime.tryParse(
        json['sourceAppVersionDate']?.toString() ?? '',
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'appUUID': appUuid,
        'appKind': appKind,
        'sourceRepositoryURL': sourceRepositoryUrl.toString(),
        'sourceAppIdentifier': sourceAppIdentifier,
        'sourceVersionID': sourceVersionId,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'sourceRepositoryIdentifier': sourceRepositoryIdentifier,
        'sourceRepositoryName': sourceRepositoryName,
        'sourceAppName': sourceAppName,
        'sourceAppVersion': sourceAppVersion,
        'sourceAppVersionDate': sourceAppVersionDate?.toIso8601String(),
      };
}

Uri? _safeOptionalUri(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      !const ['http', 'https'].contains(uri.scheme.toLowerCase()) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}
