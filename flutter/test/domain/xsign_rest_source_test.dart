import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/domain/xsign_rest_source.dart';

void main() {
  group('XSignRestSource.rowsFromJson', () {
    test('accepts a JSON array and common wrapped arrays', () {
      expect(XSignRestSource.rowsFromJson('[{"name":"A"}]').single['name'], 'A');
      expect(XSignRestSource.rowsFromJson('{"data":[{"name":"B"}]}').single['name'], 'B');
      expect(XSignRestSource.rowsFromJson('{"results":[{"name":"C"}]}').single['name'], 'C');
      expect(XSignRestSource.rowsFromJson('{"apps":[{"name":"D"}]}').single['name'], 'D');
    });

    test('rejects an unknown root shape and non-object rows', () {
      expect(() => XSignRestSource.rowsFromJson('{"items":[]}'),
          throwsA(isA<XSignRestSourceException>()));
      expect(() => XSignRestSource.rowsFromJson('[1,2]'),
          throwsA(isA<XSignRestSourceException>()));
    });
  });

  group('XSignRestSource.normalize', () {
    test('normalizes common fields and preserves explicit version links', () {
      final result = XSignRestSource.normalize([
        {
          'id': 12,
          'name_ar': 'تطبيق تجريبي',
          'bundle_id': 'com.example.app',
          'icon_url': 'https://example.com/icon.png',
          'versions': [
            {'version': '2.1', 'ipa_url': 'https://example.com/app.ipa', 'date': '2026-01-01'}
          ],
        },
      ]);
      final app = (result['apps'] as List).single as Map;
      expect(app['name'], 'تطبيق تجريبي');
      expect(app['catalogID'], 'xsign.rest.12');
      expect(app['downloadURL'], 'https://example.com/app.ipa');
      expect(app['version'], '2.1');
      expect(app['bundleIdentifier'], 'com.example.app');
      expect(app['iconURL'], 'https://example.com/icon.png');
    });

    test('filters hidden, paid, invalid and duplicate entries', () {
      final result = XSignRestSource.normalize([
        {'id': 'hidden', 'name': 'Hidden', 'url': 'https://e.test/a.ipa', 'is_hidden': true},
        {'id': 'paid', 'name': 'Paid', 'url': 'https://e.test/b.ipa', 'purchase_required': true},
        {'id': 'bad', 'name': 'Bad', 'url': 'file:///tmp/a.ipa'},
        {'id': 'same', 'name': 'First', 'url': 'https://e.test/c.ipa'},
        {'id': 'same', 'name': 'Second', 'url': 'https://e.test/d.ipa'},
      ]);
      final apps = result['apps'] as List;
      expect(apps, hasLength(1));
      expect((apps.single as Map)['name'], 'First');
    });

    test('uses numeric type mapping only when configured', () {
      final row = {'id': 'g', 'name': 'Game', 'url': 'https://e.test/g.ipa', 'type': 2};
      final withoutMapping = XSignRestSource.normalize([row]);
      expect(((withoutMapping['apps'] as List).single as Map)['isGame'], isNull);
      final withMapping = XSignRestSource.normalize([row], numericTypes: true);
      final app = (withMapping['apps'] as List).single as Map;
      expect(app['isGame'], true);
      expect(app['category'], 'games');
    });

    test('does not treat a protected or missing link as a published download', () {
      expect(
        () => XSignRestSource.normalize([
          {'id': 'x', 'name': 'Protected', 'purchase_required': false, 'allow_ipa_download': false}
        ]),
        returnsNormally,
      );
      expect(
        () => XSignRestSource.normalize([
          {'id': 'x', 'name': 'No link'}
        ]),
        throwsA(isA<XSignRestSourceException>()),
      );
    });

    test('rejects insecure URLs including credentials', () {
      expect(XSignRestSource.webUri('http://example.com/a.ipa'), isNotNull);
      expect(XSignRestSource.webUri('file:///a.ipa'), isNull);
      expect(XSignRestSource.webUri('https://u:p@example.com/a.ipa'), isNull);
    });
  });

  group('XSignPageRange', () {
    test('parses exact and unknown totals', () {
      expect(XSignPageRange.tryParse('0-249/1000')?.count, 250);
      expect(XSignPageRange.tryParse('250-499/*')?.total, isNull);
    });

    test('rejects malformed or inconsistent ranges', () {
      expect(XSignPageRange.tryParse('1-0/10'), isNull);
      expect(XSignPageRange.tryParse('0-10/10'), isNull);
      expect(XSignPageRange.tryParse('0-9'), isNull);
    });
  });

  group('XSignRestSourceFetcher', () {
    test('fetches and verifies consecutive content ranges', () async {
      final requests = <Uri>[];
      final result = await XSignRestSourceFetcher.fetch(
        Uri.parse('https://catalog.example/rest/apps?select=*'),
        requestPage: (uri, headers) async {
          requests.add(uri);
          expect(headers['Prefer'], 'count=exact');
          if (requests.length == 1) {
            return XSignRestPageResponse(
              statusCode: 200,
              contentRange: '0-0/1',
              bodyBytes: utf8.encode('[{"id":"one","name":"One","url":"https://cdn.example/one.ipa"}]'),
            );
          }
          fail('A single-row catalogue should complete in one request.');
        },
      );
      expect(requests, hasLength(1));
      expect(requests.single.queryParameters['limit'], '250');
      expect(requests.single.queryParameters['offset'], '0');
      expect(requests.single.queryParameters['order'], 'id.asc');
      expect((result['apps'] as List), hasLength(1));
    });

    test('does not accept incomplete or duplicated pages', () async {
      await expectLater(
        XSignRestSourceFetcher.fetch(
          Uri.parse('https://catalog.example/apps'),
          requestPage: (uri, headers) async => XSignRestPageResponse(
            statusCode: 200,
            contentRange: '1-1/2',
            bodyBytes: utf8.encode('[{"id":"one","name":"One","url":"https://cdn.example/one.ipa"}]'),
          ),
        ),
        throwsA(isA<XSignRestSourceException>()),
      );
    });

    test('preserves previous-catalogue safety on HTTP denial and byte limits', () async {
      await expectLater(
        XSignRestSourceFetcher.fetch(
          Uri.parse('https://catalog.example/apps'),
          requestPage: (uri, headers) async => const XSignRestPageResponse(
            statusCode: 403,
            bodyBytes: [],
          ),
        ),
        throwsA(isA<XSignRestSourceException>()),
      );
      await expectLater(
        XSignRestSourceFetcher.fetch(
          Uri.parse('https://catalog.example/apps'),
          maximumBytes: 4,
          requestPage: (uri, headers) async => XSignRestPageResponse(
            statusCode: 200,
            contentRange: '0-0/1',
            bodyBytes: utf8.encode('[{"id":"one"}]'),
          ),
        ),
        throwsA(isA<XSignRestSourceException>()),
      );
    });
  });

}
