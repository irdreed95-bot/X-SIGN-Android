import 'dashboard_models.dart';

/// Public, read-only catalogue endpoints used by the original X-SIGN app.
/// The owner source is protected and cannot be removed by user source actions.
class XSignCatalogueEndpoint {
  XSignCatalogueEndpoint._();

  static const ownerId = 'xsign.core.owned';
  static const primaryId = 'xsign.core.primary';
  static const iosBoomId = 'xsign.iosboom.public';
  static const minoaId = 'xsign.iosboom.minoa';

  static const ownerUrl =
      'https://raw.githubusercontent.com/ipablack/repo/main/repo.json';
  static const settingsUrl =
      'https://raw.githubusercontent.com/ipablack/repo/main/xsign-config.json';
  static const soonSnapshotUrl =
      'https://raw.githubusercontent.com/ipablack/repo/main/public/sources/ipasoon.json';
  static const iosBoomCatalogUrl =
      'https://raw.githubusercontent.com/ipablack/repo/main/sources/iosboom-public.json';
  static const minoaUrl =
      'https://raw.githubusercontent.com/M1noa/Sideload-Tools/main/merged-apps-original-links-no-pal.json';

  static const ownerSource = XSignManagedSource(
    id: ownerId,
    name: 'XSIGN',
    url: ownerUrl,
    format: 'altstore',
  );
  static const minoaSource = XSignManagedSource(
    id: minoaId,
    name: 'Minoa’s Combined',
    url: minoaUrl,
    format: 'altstore',
    numericTypes: true,
  );
  static const coreSources = <XSignManagedSource>[
    ownerSource,
    minoaSource,
  ];
  static bool isProtectedId(String id) =>
      coreSources.any((source) => source.id == id);
}
