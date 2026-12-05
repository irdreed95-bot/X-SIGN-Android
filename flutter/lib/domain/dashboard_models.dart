import 'dart:convert';

/// Safe URL handling shared by dashboard configuration models.
Uri? _httpsUri(Object? value, {bool allowLocalOwner = false}) {
  if (value is! String || value.trim().isEmpty) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      uri.scheme.toLowerCase() != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment) {
    return null;
  }
  return uri;
}

String? _string(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

class XSignManagedSource {
  const XSignManagedSource({
    required this.id,
    required this.name,
    required this.url,
    this.enabled = true,
    this.format = 'auto',
    this.iconUrl,
    this.rootPath,
    this.fields,
    this.numericTypes,
  });

  final String id;
  final String name;
  final String url;
  final bool? enabled;
  final String? format;
  final String? iconUrl;
  final String? rootPath;
  final Map<String, String>? fields;
  final bool? numericTypes;

  Uri? get safeUri => _httpsUri(url);

  factory XSignManagedSource.fromJson(Map<String, dynamic> json) =>
      XSignManagedSource(
        id: _string(json['id']) ?? '',
        name: _string(json['name']) ?? '',
        url: _string(json['url']) ?? '',
        enabled: json['enabled'] as bool?,
        format: _string(json['format']) ?? 'auto',
        iconUrl: _string(json['icon_url']),
        rootPath: _string(json['root_path']),
        fields: (json['fields'] as Map?)?.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ),
        numericTypes: json['numeric_types'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        if (enabled != null) 'enabled': enabled,
        if (format != null) 'format': format,
        if (iconUrl != null) 'icon_url': iconUrl,
        if (rootPath != null) 'root_path': rootPath,
        if (fields != null) 'fields': fields,
        if (numericTypes != null) 'numeric_types': numericTypes,
      };
}

class XSignStoreSection {
  const XSignStoreSection({
    required this.id,
    required this.title,
    required this.page,
    required this.kind,
    this.enabled = true,
    this.limit = 12,
    this.sourceUrl,
    this.categoryId,
    this.appIds,
    this.sort,
    this.continuous,
  });

  final String id;
  final String title;
  final String page;
  final String kind;
  final bool? enabled;
  final int? limit;
  final String? sourceUrl;
  final String? categoryId;
  final List<String>? appIds;
  final String? sort;
  final bool? continuous;

  bool get isGeneralList =>
      kind == 'apps' &&
      sourceUrl == null &&
      categoryId == null &&
      (appIds == null || appIds!.isEmpty);

  bool get continuesTodayFeed =>
      page == 'today' &&
      isGeneralList &&
      enabled != false &&
      (continuous ?? id == 'today-apps');

  int get boundedLimit => (limit ?? 12).clamp(1, 120).toInt();
  int get previewLimit =>
      kind == 'featured' && page != 'today'
          ? boundedLimit.clamp(1, 18).toInt()
          : boundedLimit;

  factory XSignStoreSection.fromJson(Map<String, dynamic> json) =>
      XSignStoreSection(
        id: _string(json['id']) ?? '',
        title: _string(json['title']) ?? '',
        page: _string(json['page']) ?? '',
        kind: _string(json['kind']) ?? '',
        enabled: json['enabled'] as bool?,
        limit: json['limit'] as int?,
        sourceUrl: _string(json['source_url']),
        categoryId: _string(json['category_id']),
        appIds: (json['app_ids'] as List?)?.whereType<String>().toList(),
        sort: _string(json['sort']),
        continuous: json['continuous'] as bool?,
      );
}

class XSignSigningLibrary {
  const XSignSigningLibrary({
    required this.id,
    required this.name,
    required this.url,
    required this.sha256,
    required this.bundles,
    required this.enabled,
  });

  final String id;
  final String name;
  final String url;
  final String sha256;
  final List<String> bundles;
  final bool enabled;

  Uri? get downloadUri {
    final validId = RegExp(r'^[a-f0-9]{32}$').hasMatch(id);
    final validHash = RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256);
    final uri = _httpsUri(url);
    final fileName = uri?.pathSegments.isNotEmpty == true
        ? uri!.pathSegments.last
        : '';
    final validFile = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,100}\.dylib$',
            caseSensitive: false)
        .hasMatch(fileName);
    if (!validId ||
        name.trim().isEmpty ||
        name.length > 80 ||
        !validHash ||
        uri == null ||
        (uri.hasPort && uri.port != 443) ||
        uri.hasQuery ||
        !validFile) {
      return null;
    }
    return uri;
  }

  bool matches(String bundle) =>
      enabled &&
      downloadUri != null &&
      bundle.isNotEmpty &&
      bundles.length >= 1 &&
      bundles.length <= 30 &&
      bundles.any((value) => value.toLowerCase() == bundle.toLowerCase());

  factory XSignSigningLibrary.fromJson(Map<String, dynamic> json) =>
      XSignSigningLibrary(
        id: _string(json['id']) ?? '',
        name: _string(json['name']) ?? '',
        url: _string(json['url']) ?? '',
        sha256: _string(json['sha256']) ?? '',
        bundles: (json['bundles'] as List?)?.whereType<String>().toList() ?? const [],
        enabled: json['enabled'] == true,
      );
}

class XSignDashboardConfig {
  const XSignDashboardConfig({
    this.experienceVersion,
    this.catalogProfile,
    this.schemaVersion,
    this.sources,
    this.sections,
    this.tabOrder,
    this.allowUserSources,
    this.signingEnabled,
    this.signingLibraries,
  });

  final int? experienceVersion;
  final String? catalogProfile;
  final int? schemaVersion;
  final List<XSignManagedSource>? sources;
  final List<XSignStoreSection>? sections;
  final List<String>? tabOrder;
  final bool? allowUserSources;
  final bool? signingEnabled;
  final List<XSignSigningLibrary>? signingLibraries;

  factory XSignDashboardConfig.fromJson(Map<String, dynamic> json) =>
      XSignDashboardConfig(
        experienceVersion: json['experience_version'] as int?,
        catalogProfile: _string(json['catalog_profile']),
        schemaVersion: json['schema_version'] as int?,
        sources: (json['sources'] as List?)
            ?.whereType<Map>()
            .map((item) => XSignManagedSource.fromJson(
                Map<String, dynamic>.from(item)))
            .toList(),
        sections: (json['sections'] as List?)
            ?.whereType<Map>()
            .map((item) => XSignStoreSection.fromJson(
                Map<String, dynamic>.from(item)))
            .toList(),
        tabOrder: (json['tab_order'] as List?)?.whereType<String>().toList(),
        allowUserSources: json['allow_user_sources'] as bool?,
        signingEnabled: json['signing_enabled'] as bool?,
        signingLibraries: (json['signing_libraries'] as List?)
            ?.whereType<Map>()
            .map((item) => XSignSigningLibrary.fromJson(
                Map<String, dynamic>.from(item)))
            .toList(),
      );

  static const originalBundleIdentifier = 'com.ipablack.xsign';
  static const primaryBundleIdentifier = 'xsign';
}

/// Mirrors the original tab IDs and default visible-tab ordering.
enum XSignTab { today, games, sources, library, search, settings, certificates }

extension XSignTabWire on XSignTab {
  String get wireName => switch (this) {
        XSignTab.today => 'today',
        XSignTab.games => 'games',
        XSignTab.sources => 'sources',
        XSignTab.library => 'library',
        XSignTab.search => 'search',
        XSignTab.settings => 'settings',
        XSignTab.certificates => 'certificates',
      };

  String get arabicTitle => switch (this) {
        XSignTab.today => 'اليوم',
        XSignTab.games => 'الألعاب',
        XSignTab.sources => 'التطبيقات',
        XSignTab.library => 'التوقيع',
        XSignTab.search => 'بحث',
        XSignTab.settings => 'الإعدادات',
        XSignTab.certificates => 'الشهادات',
      };

  static const defaults = <XSignTab>[
    XSignTab.today,
    XSignTab.games,
    XSignTab.sources,
    XSignTab.library,
    XSignTab.search,
  ];

  static List<XSignTab> visibleFromDashboard(XSignDashboardConfig? config) {
    final order = config?.tabOrder;
    if (config == null || order == null) return defaults;
    if ((config.experienceVersion ?? 0) < 3 &&
        config.catalogProfile == null &&
        listEquals(order, const ['today', 'apps', 'games', 'search', 'library'])) {
      return defaults;
    }
    final seen = <XSignTab>{};
    final result = <XSignTab>[];
    for (final value in order) {
      final normalized = value == 'apps' ? 'sources' : value;
      final tab = XSignTab.values.where((item) => item.wireName == normalized);
      if (tab.isNotEmpty &&
          defaults.contains(tab.first) &&
          seen.add(tab.first)) {
        result.add(tab.first);
      }
    }
    return result.isEmpty ? defaults : result;
  }
}

/// Small utility for safely decoding JSON payloads used by the dashboard.
Map<String, dynamic> decodeDashboardJson(String source) {
  final decoded = jsonDecode(source);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Dashboard root must be a JSON object.');
  }
  return decoded;
}

bool listEquals<T>(List<T>? a, List<T>? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null || a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
