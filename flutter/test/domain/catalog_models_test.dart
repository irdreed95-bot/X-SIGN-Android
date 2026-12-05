import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/domain/catalog_models.dart';
import 'package:x_sign/domain/xsign_rest_source.dart';

void main() {
  test('catalog models preserve app/game split, releases and artwork', () {
    final normalized = XSignRestSource.normalize([
      {
        'id': 'social',
        'name_ar': 'تطبيق اجتماعي',
        'bundle_id': 'com.example.social',
        'type': 'app',
        'icon_url': 'https://cdn.example/social.png',
        'versions': [
          {'version': '4.0', 'ipa_url': 'https://cdn.example/social-4.ipa'}
        ],
      },
      {
        'id': 'game',
        'name': 'لعبة',
        'type': 'game',
        'url': 'https://cdn.example/game.ipa',
      },
    ]);
    final catalog = XSignCatalog.fromJson(normalized);
    expect(catalog.apps, hasLength(2));
    expect(catalog.applications, hasLength(1));
    expect(catalog.games, hasLength(1));
    expect(catalog.applications.single.versions.single.version, '4.0');
    expect(catalog.applications.single.currentDownloadUrl.toString(),
        'https://cdn.example/social-4.ipa');
    expect(catalog.applications.single.iconUrl.toString(),
        'https://cdn.example/social.png');
  });

  test('catalog rejects unsafe or incomplete app records', () {
    expect(
      () => XSignCatalog.fromJson({
        'name': 'Store',
        'identifier': 'store',
        'apps': [
          {'catalogID': 'bad', 'name': 'Bad', 'downloadURL': 'file:///bad.ipa'}
        ],
      }),
      throwsA(isA<FormatException>()),
    );
  });
}
