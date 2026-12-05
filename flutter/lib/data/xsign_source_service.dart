import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/catalog_models.dart';
import '../domain/catalogue_endpoint.dart';
import '../domain/dashboard_models.dart';
import '../domain/xsign_rest_source.dart';

abstract interface class XSignSourceRepository {
  Future<List<XSignManagedSource>> readSources();
  Future<void> writeSources(List<XSignManagedSource> sources);
  Future<String?> readCatalog(String sourceId);
  Future<void> writeCatalog(String sourceId, String json);
}

class SharedPreferencesXSignSourceRepository
    implements XSignSourceRepository {
  SharedPreferencesXSignSourceRepository(this.preferences);

  static const _sourcesKey = 'xsign.flutter.sources.v1';
  static const _catalogPrefix = 'xsign.flutter.catalog.v1.';
  final SharedPreferences preferences;

  @override
  Future<List<XSignManagedSource>> readSources() async {
    final raw = preferences.getString(_sourcesKey);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((item) => XSignManagedSource.fromJson(
                Map<String, dynamic>.from(item),
              ))
          .where((source) =>
              source.id.isNotEmpty &&
              source.name.isNotEmpty &&
              source.safeUri != null &&
              source.enabled != false)
          .toList(growable: false);
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  @override
  Future<void> writeSources(List<XSignManagedSource> sources) async {
    final safeSources = sources
        .where((source) =>
            source.id.isNotEmpty &&
            source.name.isNotEmpty &&
            source.safeUri != null)
        .map((source) => source.toJson())
        .toList(growable: false);
    await preferences.setString(_sourcesKey, jsonEncode(safeSources));
  }

  String _catalogKey(String sourceId) =>
      _catalogPrefix + base64Url.encode(utf8.encode(sourceId));

  static const _compressedPrefix = 'xsign-gzip-v1:';

  @override
  Future<String?> readCatalog(String sourceId) async {
    final stored = preferences.getString(_catalogKey(sourceId));
    if (stored == null || !stored.startsWith(_compressedPrefix)) return stored;
    try {
      final compressed = base64Decode(stored.substring(_compressedPrefix.length));
      return utf8.decode(gzip.decode(compressed), allowMalformed: false);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> writeCatalog(String sourceId, String json) async {
    final bytes = utf8.encode(json);
    final compressed = gzip.encode(bytes);
    final stored = compressed.length < bytes.length
        ? _compressedPrefix + base64Encode(compressed)
        : json;
    await preferences.setString(_catalogKey(sourceId), stored);
  }
}

class XSignSourceLoadResult {
  const XSignSourceLoadResult({
    required this.catalog,
    required this.fromCache,
    this.refreshError,
  });

  final XSignCatalog catalog;
  final bool fromCache;
  final String? refreshError;
}

/// Owns source CRUD and safe catalogue refresh while keeping the last good
/// catalogue if a network refresh fails.
class XSignSourceService {
  XSignSourceService({
    required this.repository,
    http.Client? client,
    this.maximumBytes = 32 * 1024 * 1024,
    this.includeOfficialSource = true,
  }) : _client = client ?? http.Client();

  final XSignSourceRepository repository;
  final http.Client _client;
  final int maximumBytes;
  final bool includeOfficialSource;

  Future<List<XSignManagedSource>> sources() async {
    final current = await repository.readSources();
    if (!includeOfficialSource) return current;
    final custom = current
        .where((source) => !XSignCatalogueEndpoint.isProtectedId(source.id))
        .toList(growable: false);
    final seeded = [...XSignCatalogueEndpoint.coreSources, ...custom];
    await repository.writeSources(seeded);
    return seeded;
  }

  Future<void> addSource(XSignManagedSource source) async {
    if (XSignCatalogueEndpoint.isProtectedId(source.id)) {
      throw const FormatException('هذا المعرّف محجوز للسورس الرسمي.');
    }
    if (source.id.trim().isEmpty ||
        source.name.trim().isEmpty ||
        source.safeUri == null) {
      throw const FormatException('يلزم اسم ومعرّف ورابط HTTPS صالح للسورس.');
    }
    final current = await repository.readSources();
    if (current.any((item) => item.id == source.id || item.url == source.url)) {
      throw const FormatException('هذا السورس مضاف مسبقاً.');
    }
    await repository.writeSources([...current, source]);
  }

  Future<void> removeSource(String id) async {
    if (id == XSignCatalogueEndpoint.ownerId) {
      throw const FormatException('لا يمكن حذف السورس الرسمي المحمي.');
    }
    final current = await repository.readSources();
    await repository.writeSources(
      current.where((source) => source.id != id).toList(growable: false),
    );
  }

  Future<XSignSourceLoadResult> refresh(XSignManagedSource source) async {
    final uri = source.safeUri;
    if (uri == null || source.enabled == false) {
      throw const FormatException('رابط السورس غير صالح أو معطّل.');
    }

    final cachedJson = await repository.readCatalog(source.id);
    XSignCatalog? cached;
    if (cachedJson != null) {
      try {
        cached = XSignCatalog.decode(cachedJson);
      } on FormatException {
        cached = null;
      }
    }

    try {
      if (XSignCatalogueEndpoint.isProtectedId(source.id) ||
          source.format?.toLowerCase() == 'altstore') {
        final response = await _client
            .get(uri, headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 30));
        if (response.statusCode == 401 || response.statusCode == 403) {
          throw const XSignRestSourceException.permissionDenied();
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw XSignRestSourceException.http(response.statusCode);
        }
        if (response.bodyBytes.isEmpty || response.bodyBytes.length > maximumBytes) {
          throw const XSignRestSourceException.tooLarge();
        }
        final decoded = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: false));
        if (decoded is! Map) {
          throw const XSignRestSourceException.schema();
        }
        final document = Map<String, dynamic>.from(decoded);
        final rawApps = document['apps'];
        if (rawApps is! List || rawApps.any((item) => item is! Map)) {
          throw const XSignRestSourceException.schema();
        }
        final normalized = XSignRestSource.normalize(
          rawApps.map((item) => Map<String, dynamic>.from(item as Map)).toList(),
          allowPublishedFreeLinks: true,
          numericTypes: XSignRestSource.usesNumericTypes(source),
        );
        normalized['name'] = XSignRestSource.text(document, const ['name']) ?? source.name;
        normalized['identifier'] = XSignRestSource.text(document, const ['identifier']) ?? source.id;
        normalized['subtitle'] = XSignRestSource.text(document, const ['subtitle']) ?? '';
        final catalog = XSignCatalog.fromJson(normalized);
        await repository.writeCatalog(
          source.id,
          XSignRestSource.encodeNormalized(normalized),
        );
        return XSignSourceLoadResult(catalog: catalog, fromCache: false);
      }

      final normalized = await XSignRestSourceFetcher.fetch(
        uri,
        configuration: source,
        maximumBytes: maximumBytes,
        requestPage: (pageUri, headers) async {
          final request = http.Request('GET', pageUri)
            ..followRedirects = false
            ..headers.addAll(headers);
          final streamed = await _client.send(request).timeout(
                const Duration(seconds: 25),
              );
          final bytes = await streamed.stream.toBytes().timeout(
                const Duration(seconds: 45),
              );
          return XSignRestPageResponse(
            statusCode: streamed.statusCode,
            bodyBytes: bytes,
            contentRange: streamed.headers['content-range'],
          );
        },
      );
      final catalog = XSignCatalog.fromJson(normalized);
      await repository.writeCatalog(
        source.id,
        XSignRestSource.encodeNormalized(normalized),
      );
      return XSignSourceLoadResult(catalog: catalog, fromCache: false);
    } catch (error) {
      if (cached != null) {
        return XSignSourceLoadResult(
          catalog: cached,
          fromCache: true,
          refreshError: error.toString(),
        );
      }
      rethrow;
    }
  }

  void dispose() => _client.close();
}
