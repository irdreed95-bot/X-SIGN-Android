import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/domain/dashboard_models.dart';

void main() {
  group('XSignManagedSource', () {
    test('accepts secure source URLs and rejects credentials or fragments', () {
      final good = XSignManagedSource(
        id: 'source-1',
        name: 'Catalog',
        url: 'https://example.com/catalog.json',
      );
      final badCredentials = XSignManagedSource(
        id: 'source-2',
        name: 'Unsafe',
        url: 'https://user:pass@example.com/catalog.json',
      );
      final badFragment = XSignManagedSource(
        id: 'source-3',
        name: 'Unsafe',
        url: 'https://example.com/catalog.json#private',
      );

      expect(good.safeUri, isNotNull);
      expect(badCredentials.safeUri, isNull);
      expect(badFragment.safeUri, isNull);
    });
  });

  group('XSignStoreSection', () {
    test('clamps section limits and preserves today-feed policy', () {
      final section = XSignStoreSection(
        id: 'today-apps',
        title: 'Today',
        page: 'today',
        kind: 'apps',
        limit: 500,
      );
      expect(section.boundedLimit, 120);
      expect(section.continuesTodayFeed, isTrue);
      expect(section.previewLimit, 120);
    });

    test('featured previews are capped at eighteen', () {
      final section = XSignStoreSection(
        id: 'featured',
        title: 'Featured',
        page: 'games',
        kind: 'featured',
        limit: 80,
      );
      expect(section.previewLimit, 18);
    });
  });

  group('XSignDashboardConfig', () {
    test('maps legacy apps tab and removes duplicate or unsupported tabs', () {
      final config = XSignDashboardConfig.fromJson({
        'experience_version': 3,
        'tab_order': ['today', 'apps', 'games', 'apps', 'unknown'],
      });
      expect(
        XSignTabWire.visibleFromDashboard(config),
        [XSignTab.today, XSignTab.sources, XSignTab.games],
      );
    });

    test('uses original default tabs when dashboard order is absent', () {
      expect(XSignTabWire.visibleFromDashboard(null), XSignTabWire.defaults);
    });
  });
}
