import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_sign/data/xsign_source_service.dart';
import 'package:x_sign/domain/dashboard_models.dart';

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
    expect(request.followRedirects, isFalse);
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
    expect(await service.sources(), [source]);
    await expectLater(
      service.addSource(source),
      throwsA(isA<FormatException>()),
    );
    await service.removeSource(source.id);
    expect(await service.sources(), isEmpty);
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
