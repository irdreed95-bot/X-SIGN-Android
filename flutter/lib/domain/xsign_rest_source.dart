import 'dart:convert';

import 'dashboard_models.dart';

/// Mirrors the public JSON catalogue adapter in the original Swift app.
/// This class only normalizes data explicitly published by a source; it never
/// manufactures download links or bypasses a source's access controls.
class XSignRestSource {
  XSignRestSource._();

  static const identifier = 'xsign.core.primary';
  static const pageSize = 250;
  static const maximumRows = 50000;
  static const downloadLinkFields = <String>[
    'downloadURL',
    'download_url',
    'ipa_url',
    'ipaUrl',
    'ipa_link',
    'download_link',
    'downloadLink',
    'down',
    'link',
    'url',
  ];

  static List<Map<String, dynamic>> rowsFromJson(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      rethrow;
    }
    if (decoded is List) return _mapRows(decoded);
    if (decoded is Map) {
      for (final key in const ['data', 'results', 'apps']) {
        final value = decoded[key];
        if (value is List) return _mapRows(value);
      }
    }
    throw const XSignRestSourceException.schema();
  }

  static List<Map<String, dynamic>> _mapRows(List values) {
    if (values.any((item) => item is! Map)) {
      throw const XSignRestSourceException.schema();
    }
    return values
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList(growable: false);
  }

  static String? text(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      final candidate = value is bool
          ? (value ? 'true' : 'false')
          : value is String || value is num
              ? value.toString()
              : null;
      if (candidate != null && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return null;
  }

  static Uri? webUri(Object? value) {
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

  static bool? gameFlag(Map<String, dynamic> row) {
    for (final key in const ['isGame', 'is_game']) {
      switch (text(row, [key])?.toLowerCase()) {
        case '1':
        case 'true':
        case 'yes':
          return true;
        case '0':
        case 'false':
        case 'no':
          return false;
      }
    }
    for (final key in const ['type', 'contentType']) {
      switch (text(row, [key])?.toLowerCase()) {
        case 'game':
        case 'games':
        case 'gaming':
          return true;
        case 'app':
        case 'apps':
        case 'application':
          return false;
      }
    }
    return null;
  }

  static bool usesNumericTypes(XSignManagedSource? source) =>
      source?.numericTypes ?? (source?.id.startsWith('xsign.iosboom.') ?? false);

  /// Applies the original source-specific numeric convention: 1 = app, 2 = game.
  static bool applyNumericType(Map<String, dynamic> row) {
    if (gameFlag(row) != null) return false;
    final type = int.tryParse(text(row, const ['type']) ?? '');
    if (type != 1 && type != 2) return false;
    row['isGame'] = type == 2;
    const categoryFields = [
      'category',
      'categories',
      'categoryId',
      'category_id',
      'category_name',
      'primaryGenre',
      'primaryGenreName',
      'genre',
      'primaryGenreId',
      'genreId',
      'genres',
      'genreIds',
    ];
    final hasCategory = categoryFields.any((key) {
      final value = row[key];
      if (value == null) return false;
      if (value is List || value is Map) return value.isNotEmpty;
      return text(row, [key]) != null;
    });
    if (type == 2 && !hasCategory) row['category'] = 'games';
    return true;
  }

  static bool _excluded(Map<String, dynamic> row, bool allowPublishedFreeLinks) {
    if (row['is_hidden'] == true ||
        row['hide_in_library'] == true ||
        row['purchase_required'] == true) {
      return true;
    }
    return row['allow_ipa_download'] == false &&
        !(allowPublishedFreeLinks && row['purchase_required'] == false);
  }

  static Map<String, dynamic> normalize(
    List<Map<String, dynamic>> input, {
    bool allowPublishedFreeLinks = false,
    bool numericTypes = false,
  }) {
    final apps = <Map<String, dynamic>>[];
    final categories = <Map<String, dynamic>>[];
    final categoryIndexes = <String, int>{};
    final seen = <String>{};

    for (final original in input) {
      if (_excluded(original, allowPublishedFreeLinks)) continue;
      final row = Map<String, dynamic>.from(original);
      if (numericTypes) applyNumericType(row);
      final name = text(row, const ['name_ar', 'name', 'app_name', 'title']);
      if (name == null) continue;

      final versions = <Map<String, dynamic>>[];
      final rawVersions = row['versions'];
      if (rawVersions is List) {
        for (final raw in rawVersions.whereType<Map>()) {
          final version = Map<String, dynamic>.from(raw);
          final number = text(version, const ['version', 'version_number', 'app_version']);
          final link = _firstWebLink(version);
          if (number == null || link == null) continue;
          versions.add({
            'version': number,
            'downloadURL': link.toString(),
            if (text(version, const ['date', 'version_date', 'released_at']) case final date?) 'date': date,
          });
        }
      }

      final link = versions.isNotEmpty
          ? webUri(versions.first['downloadURL'])
          : _firstWebLink(row);
      if (link == null) continue;

      final bundle = text(row, const [
        'bundleIdentifier',
        'bundle_id',
        'bundleId',
        'bundle_identifier',
        'package_name',
      ]);
      final key = text(row, const ['id', 'uuid', 'app_id']) ??
          '${bundle ?? ''}|$name|${link.path.isEmpty ? link.toString() : link.path}';
      if (!seen.add(key)) continue;

      final app = <String, dynamic>{
        'name': name,
        'catalogID': 'xsign.rest.$key',
        'downloadURL': link.toString(),
        'localizedDescription': text(row, const [
              'description_ar',
              'localizedDescription',
              'description',
              'app_description',
              'details',
            ]) ??
            '',
      };
      if (bundle != null) app['bundleIdentifier'] = bundle;
      if (versions.isNotEmpty) {
        app['versions'] = versions;
        app['version'] = versions.first['version'];
      } else if (text(row, const ['version', 'app_version', 'version_number']) case final version?) {
        app['version'] = version;
      }

      final icon = webUri(text(row, const ['iconURL', 'icon_url', 'icon', 'image_url', 'image']));
      if (icon != null) app['iconURL'] = icon.toString();
      final developer = text(row, const ['developer_name', 'developerName', 'developer', 'author']);
      if (developer != null) app['developerName'] = developer;
      final subtitle = text(row, const ['subtitle_ar', 'subtitle', 'short_description']);
      if (subtitle != null) app['subtitle'] = subtitle;
      final size = int.tryParse(text(row, const ['size', 'file_size', 'size_bytes']) ?? '');
      if (size != null && size >= 0) app['size'] = size;

      if (row['skipAppStoreLookup'] is bool) {
        app['skipAppStoreLookup'] = row['skipAppStoreLookup'];
      } else if (bundle == null) {
        app['skipAppStoreLookup'] = true;
      }
      app['isGame'] = gameFlag(row);

      for (final key in const [
        'category',
        'categories',
        'categoryId',
        'category_id',
        'genre',
        'genres',
        'genreId',
        'genreIds',
        'primaryGenre',
        'primaryGenreName',
        'primaryGenreId',
        'type',
      ]) {
        final value = row[key];
        if (value != null) app[key] = value;
      }

      final artwork = webUri(text(row, const [
        'artworkURL',
        'bannerURL',
        'headerURL',
        'banner_url',
        'header_url',
      ]));
      if (artwork != null) app['artworkURL'] = artwork.toString();

      final category = text(row, const [
        'category',
        'categoryId',
        'category_id',
        'category_name',
        'genre',
        'genreId',
        'primaryGenreId',
      ]);
      if (category != null) {
        final categoryKey = category.trim().toLowerCase();
        if (categoryKey.isNotEmpty) {
          final existing = categoryIndexes[categoryKey];
          if (app['category'] is! Map && app['category'] is! List) {
            app['category'] = category;
          }
          final categoryName = text(row, const ['category_name']);
          if (existing != null) {
            if (categoryName != null &&
                categories[existing]['name'] == categories[existing]['id']) {
              categories[existing]['name'] = categoryName;
            }
          } else {
            categoryIndexes[categoryKey] = categories.length;
            categories.add({
              'id': category,
              'name': categoryName ?? category,
              if (const ['game', 'games', 'ألعاب', 'العاب', 'الألعاب']
                  .contains(categoryKey)) 'isGame': true,
            });
          }
        }
      }

      final screenshots = row['screenshots'] ?? row['screenshot_urls'];
      if (screenshots is List && screenshots.every((value) => value is String)) {
        app['screenshotURLs'] = screenshots
            .cast<String>()
            .map(webUri)
            .whereType<Uri>()
            .map((uri) => uri.toString())
            .toList();
      }
      apps.add(app);
    }

    final visibleRows = input.where(
      (row) => !_excluded(row, allowPublishedFreeLinks),
    );
    final hasPublishedLink = visibleRows.any((row) {
      if (_firstWebLink(row) != null) return true;
      final versions = row['versions'];
      return versions is List &&
          versions.whereType<Map>().any((version) => _firstWebLink(Map<String, dynamic>.from(version)) != null);
    });
    if (visibleRows.isNotEmpty &&
        apps.isEmpty &&
        !(allowPublishedFreeLinks && !hasPublishedLink)) {
      throw const XSignRestSourceException.schema();
    }

    return {
      'name': 'متجر بلس',
      'identifier': identifier,
      'subtitle': 'مكتبة XSign',
      'apps': apps,
      'categories': categories,
    };
  }

  static Uri? _firstWebLink(Map<String, dynamic> row) {
    for (final key in downloadLinkFields) {
      final uri = webUri(row[key]);
      if (uri != null) return uri;
    }
    return null;
  }

  static String encodeNormalized(Map<String, dynamic> catalog) =>
      jsonEncode(catalog);
}

/// Content-Range parser used to reject partial or inconsistent paginated feeds.
class XSignPageRange {
  const XSignPageRange({
    required this.start,
    required this.end,
    required this.total,
  });

  final int start;
  final int end;
  final int? total;

  static XSignPageRange? tryParse(String? header) {
    if (header == null) return null;
    final match = RegExp(r'^(\d+)-(\d+)/(\d+|\*)$').firstMatch(header.trim());
    if (match == null) return null;
    final start = int.parse(match.group(1)!);
    final end = int.parse(match.group(2)!);
    final totalText = match.group(3)!;
    final total = totalText == '*' ? null : int.parse(totalText);
    if (start < 0 || end < start || (total != null && total <= end)) return null;
    return XSignPageRange(start: start, end: end, total: total);
  }

  int get count => end - start + 1;
}

class XSignRestSourceException implements Exception {
  const XSignRestSourceException.schema()
      : kind = XSignRestSourceFailure.schema,
        statusCode = null;
  const XSignRestSourceException.permissionDenied()
      : kind = XSignRestSourceFailure.permissionDenied,
        statusCode = null;
  const XSignRestSourceException.pagination()
      : kind = XSignRestSourceFailure.pagination,
        statusCode = null;
  const XSignRestSourceException.tooLarge()
      : kind = XSignRestSourceFailure.tooLarge,
        statusCode = null;
  const XSignRestSourceException.http(int status)
      : kind = XSignRestSourceFailure.http,
        statusCode = status;

  final XSignRestSourceFailure kind;
  final int? statusCode;

  @override
  String toString() => switch (kind) {
        XSignRestSourceFailure.schema => 'JSON لا يحتوي حقول اسم ورابط تنزيل معروفة.',
        XSignRestSourceFailure.permissionDenied =>
          'رفض خادم السورس الوصول (401/403). يلزم أن يسمح مالكه بالقراءة.',
        XSignRestSourceFailure.pagination =>
          'لم يمكن التأكد من اكتمال صفحات السورس؛ لم تُستبدل النسخة المحفوظة.',
        XSignRestSourceFailure.tooLarge =>
          'السورس أكبر من حدود القراءة الآمنة؛ لم تُستبدل النسخة المحفوظة.',
        XSignRestSourceFailure.http => 'تعذّر جلب السورس (HTTP $statusCode).',
      };
}

enum XSignRestSourceFailure { permissionDenied, schema, pagination, tooLarge, http }

/// A single HTTP page returned by an injected transport. Keeping transport
/// separate makes pagination verifiable without making live network requests
/// from domain tests.
class XSignRestPageResponse {
  const XSignRestPageResponse({
    required this.statusCode,
    required this.bodyBytes,
    this.contentRange,
  });

  final int statusCode;
  final List<int> bodyBytes;
  final String? contentRange;
}

typedef XSignRestPageRequest = Future<XSignRestPageResponse> Function(
  Uri uri,
  Map<String, String> headers,
);

class XSignRestSourceFetcher {
  /// Fetches a public HTTPS JSON table in stable, range-verified pages.
  ///
  /// The caller supplies the HTTP transport so the app can apply its normal
  /// networking and cancellation policies. Incomplete pages are rejected;
  /// callers should keep the previously stored catalogue on any exception.
  static Future<Map<String, dynamic>> fetch(
    Uri sourceUri, {
    required XSignRestPageRequest requestPage,
    XSignManagedSource? configuration,
    int maximumBytes = 32 * 1024 * 1024,
  }) async {
    if (sourceUri.scheme.toLowerCase() != 'https' ||
        sourceUri.host.isEmpty ||
        sourceUri.userInfo.isNotEmpty ||
        sourceUri.hasFragment ||
        maximumBytes <= 0) {
      throw const XSignRestSourceException.schema();
    }

    final allRows = <Map<String, dynamic>>[];
    final identities = <String>{};
    var offset = 0;
    var totalBytes = 0;
    int? expectedTotal;

    for (var pageNumber = 0; pageNumber < 500; pageNumber++) {
      final query = Map<String, String>.from(sourceUri.queryParameters)
        ..remove('limit')
        ..remove('offset');
      query.putIfAbsent('order', () => 'id.asc');
      query['limit'] = '${XSignRestSource.pageSize}';
      query['offset'] = '$offset';
      final pageUri = sourceUri.replace(queryParameters: query);
      final response = await requestPage(pageUri, const {
        'Accept': 'application/json',
        'User-Agent': 'XSign/1.0',
        'Prefer': 'count=exact',
      });

      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const XSignRestSourceException.permissionDenied();
      }
      if (response.statusCode == 416 &&
          response.contentRange == '*/$offset' &&
          (expectedTotal == null || expectedTotal == offset)) {
        return XSignRestSource.normalize(
          allRows,
          allowPublishedFreeLinks: true,
          numericTypes: XSignRestSource.usesNumericTypes(configuration),
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw XSignRestSourceException.http(response.statusCode);
      }

      totalBytes += response.bodyBytes.length;
      if (response.bodyBytes.isEmpty && response.contentRange == null) {
        if (expectedTotal != null && expectedTotal != offset) {
          throw const XSignRestSourceException.pagination();
        }
        return XSignRestSource.normalize(
          allRows,
          allowPublishedFreeLinks: true,
          numericTypes: XSignRestSource.usesNumericTypes(configuration),
        );
      }
      if (totalBytes > maximumBytes) {
        throw const XSignRestSourceException.tooLarge();
      }

      final page = XSignRestSource.rowsFromJson(
        utf8.decode(response.bodyBytes, allowMalformed: false),
      );
      if (page.isEmpty) {
        if (expectedTotal != null && expectedTotal != offset) {
          throw const XSignRestSourceException.pagination();
        }
        return XSignRestSource.normalize(
          allRows,
          allowPublishedFreeLinks: true,
          numericTypes: XSignRestSource.usesNumericTypes(configuration),
        );
      }

      final range = XSignPageRange.tryParse(response.contentRange);
      if (range == null || range.start != offset || range.count != page.length) {
        throw const XSignRestSourceException.pagination();
      }
      if (range.total != null) {
        if (expectedTotal != null && expectedTotal != range.total) {
          throw const XSignRestSourceException.pagination();
        }
        expectedTotal = range.total;
      }
      for (final row in page) {
        final id = XSignRestSource.text(row, const ['id']);
        if (id != null && !identities.add(id)) {
          throw const XSignRestSourceException.pagination();
        }
      }
      allRows.addAll(page);
      if (allRows.length > XSignRestSource.maximumRows) {
        throw const XSignRestSourceException.tooLarge();
      }
      offset += page.length;
      if (range.total != null && range.end + 1 >= range.total!) {
        return XSignRestSource.normalize(
          allRows,
          allowPublishedFreeLinks: true,
          numericTypes: XSignRestSource.usesNumericTypes(configuration),
        );
      }
    }
    throw const XSignRestSourceException.pagination();
  }
}
