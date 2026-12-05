import 'dashboard_models.dart';
import 'xsign_rest_source.dart';

/// A normalized catalogue release. URLs remain external and are revalidated
/// before any download action is offered by the presentation layer.
class XSignCatalogVersion {
  const XSignCatalogVersion({
    required this.version,
    required this.downloadUrl,
    this.date,
  });

  final String version;
  final Uri downloadUrl;
  final String? date;

  factory XSignCatalogVersion.fromJson(Map<String, dynamic> json) {
    final version = XSignRestSource.text(
      json,
      const ['version', 'version_number', 'app_version'],
    );
    final url = XSignRestSource.webUri(
      XSignRestSource.text(json, XSignRestSource.downloadLinkFields),
    );
    if (version == null || url == null) {
      throw const FormatException('Invalid catalogue release.');
    }
    return XSignCatalogVersion(
      version: version,
      downloadUrl: url,
      date: XSignRestSource.text(json, const ['date', 'version_date', 'released_at']),
    );
  }
}

class XSignCatalogApp {
  const XSignCatalogApp({
    required this.catalogId,
    required this.name,
    required this.downloadUrl,
    required this.description,
    required this.versions,
    this.bundleIdentifier,
    this.version,
    this.iconUrl,
    this.developerName,
    this.subtitle,
    this.sizeBytes,
    this.isGame,
    this.categoryId,
    this.screenshotUrls = const [],
    this.artworkUrl,
  });

  final String catalogId;
  final String name;
  final Uri downloadUrl;
  final String description;
  final List<XSignCatalogVersion> versions;
  final String? bundleIdentifier;
  final String? version;
  final Uri? iconUrl;
  final String? developerName;
  final String? subtitle;
  final int? sizeBytes;
  final bool? isGame;
  final String? categoryId;
  final List<Uri> screenshotUrls;
  final Uri? artworkUrl;

  Uri get currentDownloadUrl =>
      versions.isNotEmpty ? versions.first.downloadUrl : downloadUrl;

  factory XSignCatalogApp.fromJson(Map<String, dynamic> json) {
    final name = XSignRestSource.text(json, const ['name']);
    final id = XSignRestSource.text(json, const ['catalogID', 'id']);
    final download = XSignRestSource.webUri(
      XSignRestSource.text(json, XSignRestSource.downloadLinkFields),
    );
    if (name == null || id == null || download == null) {
      throw const FormatException('Invalid catalogue app.');
    }
    final rawVersions = json['versions'];
    final versions = rawVersions is List
        ? rawVersions
            .whereType<Map>()
            .map((item) => XSignCatalogVersion.fromJson(
                  Map<String, dynamic>.from(item),
                ))
            .toList(growable: false)
        : const <XSignCatalogVersion>[];
    final icon = XSignRestSource.webUri(json['iconURL']);
    final artwork = XSignRestSource.webUri(json['artworkURL']);
    final rawShots = json['screenshotURLs'];
    final shots = rawShots is List
        ? rawShots.map(XSignRestSource.webUri).whereType<Uri>().toList(growable: false)
        : const <Uri>[];
    final category = XSignRestSource.text(
      json,
      const ['category', 'categoryId', 'category_id', 'genre', 'genreId'],
    );
    final size = json['size'];
    return XSignCatalogApp(
      catalogId: id,
      name: name,
      downloadUrl: download,
      description: XSignRestSource.text(
            json,
            const ['localizedDescription', 'description', 'details'],
          ) ??
          '',
      versions: versions,
      bundleIdentifier: XSignRestSource.text(
        json,
        const ['bundleIdentifier', 'bundle_id', 'bundleId'],
      ),
      version: XSignRestSource.text(json, const ['version', 'app_version']),
      iconUrl: icon,
      developerName: XSignRestSource.text(
        json,
        const ['developerName', 'developer_name', 'developer'],
      ),
      subtitle: XSignRestSource.text(json, const ['subtitle']),
      sizeBytes: size is num && size >= 0 ? size.toInt() : null,
      isGame: json['isGame'] as bool?,
      categoryId: category,
      screenshotUrls: shots,
      artworkUrl: artwork,
    );
  }
}

class XSignCatalogCategory {
  const XSignCatalogCategory({
    required this.id,
    required this.name,
    this.isGame = false,
  });

  final String id;
  final String name;
  final bool isGame;

  factory XSignCatalogCategory.fromJson(Map<String, dynamic> json) {
    final id = XSignRestSource.text(json, const ['id']);
    final name = XSignRestSource.text(json, const ['name']);
    if (id == null || name == null) {
      throw const FormatException('Invalid catalogue category.');
    }
    return XSignCatalogCategory(
      id: id,
      name: name,
      isGame: json['isGame'] == true,
    );
  }
}

class XSignCatalog {
  const XSignCatalog({
    required this.name,
    required this.identifier,
    required this.subtitle,
    required this.apps,
    required this.categories,
  });

  final String name;
  final String identifier;
  final String subtitle;
  final List<XSignCatalogApp> apps;
  final List<XSignCatalogCategory> categories;

  List<XSignCatalogApp> get applications =>
      apps.where((app) => app.isGame != true).toList(growable: false);

  List<XSignCatalogApp> get games =>
      apps.where((app) => app.isGame == true).toList(growable: false);

  factory XSignCatalog.fromJson(Map<String, dynamic> json) {
    final name = XSignRestSource.text(json, const ['name']);
    final identifier = XSignRestSource.text(json, const ['identifier']);
    final subtitle = XSignRestSource.text(json, const ['subtitle']) ?? '';
    final rawApps = json['apps'];
    final rawCategories = json['categories'];
    if (name == null || identifier == null || rawApps is! List) {
      throw const FormatException('Invalid catalogue document.');
    }
    final apps = rawApps
        .whereType<Map>()
        .map((item) => XSignCatalogApp.fromJson(Map<String, dynamic>.from(item)))
        .toList(growable: false);
    final categories = rawCategories is List
        ? rawCategories
            .whereType<Map>()
            .map((item) => XSignCatalogCategory.fromJson(
                  Map<String, dynamic>.from(item),
                ))
            .toList(growable: false)
        : const <XSignCatalogCategory>[];
    return XSignCatalog(
      name: name,
      identifier: identifier,
      subtitle: subtitle,
      apps: apps,
      categories: categories,
    );
  }

  factory XSignCatalog.decode(String source) =>
      XSignCatalog.fromJson(decodeDashboardJson(source));
}
