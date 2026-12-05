import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_sign/data/xsign_source_service.dart';
import 'package:x_sign/domain/dashboard_models.dart';
import 'package:x_sign/domain/catalogue_endpoint.dart';

class MemorySourceRepository implements XSignSourceRepository {
  final List<XSignManagedSource> storedSources = [];
  final Map<String, String> catalogs = {};

  @override
  Future<List<XSignManagedSource>> readSources() async =>
      List.unmodifiable(storedSources);

  @override
  Future<void> writeSources(List<XSignManagedSource> sources) async {
    storedSources
      ..clear()
      ..addAll(sources);
  }

  @override
  Future<String?> readCatalog(String sourceId) async => catalogs[sourceId];

  @override
  Future<void> writeCatalog(String sourceId, String json) async {
    catalogs[sourceId] = json;
  }
}

class FakeCatalogClient extends http.BaseClient {
  FakeCatalogClient(this.statusCode, this.body, {this.contentRange});

  final int statusCode;
  final String body;
  final String? contentRange;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      Stream.value(utf8.encode(body)),
      statusCode,
      headers: {
        if (contentRange != null) 'content-range': contentRange!,
      },
    );
  }
}

void main() {
  late MemorySourceRepository repository;

  setUp(() {
    repository = MemorySourceRepository();
  });

  test('adds, rejects duplicate and removes a managed HTTPS source', () async {
    final service = XSignSourceService(repository: repository);
    const source = XSignManagedSource(
      id: 'community',
      name: 'Community',
      url: 'https://catalog.example/apps.json',
    );
    await service.addSource(source);
    expect(await service.sources(), [
      XSignCatalogueEndpoint.ownerSource,
      XSignCatalogueEndpoint.minoaSource,
      source,
    ]);
    await expectLater(
      service.addSource(source),
      throwsA(isA<FormatException>()),
    );
    await service.removeSource(source.id);
    expect(await service.sources(), XSignCatalogueEndpoint.coreSources);
    service.dispose();
  });

  test('seeds the official catalogue and prevents its removal', () async {
    final service = XSignSourceService(repository: repository);
    expect(await service.sources(), XSignCatalogueEndpoint.coreSources);
    await expectLater(
      service.removeSource(XSignCatalogueEndpoint.ownerId),
      throwsA(isA<FormatException>()),
    );
    service.dispose();
  });

  test('reserves the official source identity and repairs a spoofed saved row', () async {
    repository.storedSources.add(const XSignManagedSource(
      id: XSignCatalogueEndpoint.ownerId,
      name: 'Fake official source',
      url: 'https://attacker.example/catalog.json',
      format: 'altstore',
    ));
    final service = XSignSourceService(repository: repository);
    final sources = await service.sources();
    expect(sources.first.url, XSignCatalogueEndpoint.ownerUrl);
    expect(sources[1].url, XSignCatalogueEndpoint.minoaUrl);
    await expectLater(
      service.addSource(const XSignManagedSource(
        id: XSignCatalogueEndpoint.ownerId,
        name: 'Spoof',
        url: 'https://attacker.example/catalog.json',
      )),
      throwsA(isA<FormatException>()),
    );
    service.dispose();
  });

  test('loads the official AltStore JSON without REST pagination headers', () async {
    final source = XSignCatalogueEndpoint.ownerSource;
    final client = FakeCatalogClient(200, jsonEncode({
      'name': 'XSIGN',
      'identifier': 'xsign.core.owned',
      'subtitle': 'سورس xsign الرسمي',
      'apps': [
        {
          'catalogID': 'xsign.releases.com.example.app',
          'name': 'Example App',
          'downloadURL': 'https://cdn.example/app.ipa',
          'iconURL': 'https://cdn.example/icon.png',
          'version': '2.0',
          'versions': [
            {'version': '2.0', 'downloadURL': 'https://cdn.example/app.ipa'}
          ],
        }
      ],
      'categories': [],
    }));
    final service = XSignSourceService(repository: repository, client: client);
    final result = await service.refresh(source);
    expect(result.catalog.name, 'XSIGN');
    expect(result.catalog.apps.single.name, 'Example App');
    expect(result.catalog.apps.single.versions.single.version, '2.0');
    expect(result.fromCache, isFalse);
    expect(repository.catalogs, contains(XSignCatalogueEndpoint.ownerId));
    service.dispose();
  });

  test('maps numeric type 2 to a game in the Minoa feed', () async {
    final service = XSignSourceService(
      repository: repository,
      client: FakeCatalogClient(200, jsonEncode({
        'name': 'Minoa Combined',
        'identifier': XSignCatalogueEndpoint.minoaId,
        'apps': [
          {
            'name': 'Sample Game',
            'type': 2,
            'bundleIdentifier': 'com.example.game',
            'downloadURL': 'https://cdn.example/game.ipa',
          },
          {
            'name': 'Sample Utility',
            'type': 1,
            'bundleIdentifier': 'com.example.utility',
            'downloadURL': 'https://cdn.example/utility.ipa',
          },
        ],
      })),
    );
    final result = await service.refresh(XSignCatalogueEndpoint.minoaSource);
    expect(result.catalog.apps.first.isGame, isTrue);
    expect(result.catalog.apps.last.isGame, isFalse);
    service.dispose();
  });

  test('rejects insecure source URLs', () async {
    final service = XSignSourceService(repository: repository);
    await expectLater(
      service.addSource(const XSignManagedSource(
        id: 'unsafe',
        name: 'Unsafe',
        url: 'http://catalog.example/apps.json',
      )),
      throwsA(isA<FormatException>()),
    );
    service.dispose();
  });

  test('refreshes and persists a successfully normalized catalogue', () async {
    final service = XSignSourceService(
      repository: repository,
      client: FakeCatalogClient(
        200,
        '[{"id":"one","name":"One","url":"https://cdn.example/one.ipa"}]',
        contentRange: '0-0/1',
      ),
    );
    const source = XSignManagedSource(
      id: 'community',
      name: 'Community',
      url: 'https://catalog.example/apps',
    );
    final result = await service.refresh(source);
    expect(result.fromCache, isFalse);
    expect(result.catalog.apps.single.name, 'One');
    expect(repository.catalogs, contains('community'));
    service.dispose();
  });

  test('returns the last good cache when refresh is denied', () async {
    final oldCatalog = {
      'name': 'Old Store',
      'identifier': 'old-store',
      'subtitle': '',
      'apps': [
        {
          'catalogID': 'old',
          'name': 'Saved app',
          'downloadURL': 'https://cdn.example/saved.ipa',
          'localizedDescription': '',
        }
      ],
      'categories': [],
    };
    repository.catalogs['community'] = jsonEncode(oldCatalog);
    final service = XSignSourceService(
      repository: repository,
      client: FakeCatalogClient(403, ''),
    );
    const source = XSignManagedSource(
      id: 'community',
      name: 'Community',
      url: 'https://catalog.example/apps',
    );
    final result = await service.refresh(source);
    expect(result.fromCache, isTrue);
    expect(result.catalog.apps.single.name, 'Saved app');
    expect(result.refreshError, contains('رفض'));
    service.dispose();
  });

  test('persists sources and catalogue JSON using SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final persistent = SharedPreferencesXSignSourceRepository(preferences);
    const source = XSignManagedSource(
      id: 'official',
      name: 'Official',
      url: 'https://example.com/catalog.json',
    );
    await persistent.writeSources([source]);
    await persistent.writeCatalog('official', '{"name":"store"}');
    expect((await persistent.readSources()).single.id, 'official');
    expect(await persistent.readCatalog('official'), '{"name":"store"}');
  });
}
