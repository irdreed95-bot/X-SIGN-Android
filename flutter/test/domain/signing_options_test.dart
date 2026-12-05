import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/domain/signing_options.dart';

void main() {
  test('default options mirror the original signing defaults', () {
    final options = XSignSigningOptions.defaults();
    expect(options.appAppearance, XSignAppAppearance.defaultAppearance);
    expect(options.minimumAppRequirement,
        XSignMinimumAppRequirement.defaultRequirement);
    expect(options.signingOption, XSignSigningOption.defaultOption);
    expect(options.injectPath, XSignInjectPath.executablePath);
    expect(options.injectFolder, XSignInjectFolder.frameworks);
    expect(options.ppqString, hasLength(6));
    expect(options.ppqProtection, isFalse);
    expect(options.dynamicProtection, isFalse);
    expect(options.injectionFiles, isEmpty);
    expect(options.removeFiles, isEmpty);
  });

  test('merges partial saved options with current defaults', () {
    final options = XSignSigningOptions.fromJson({
      'appName': 'Custom app',
      'fileSharing': true,
      'injectPath': '@rpath',
      'unknownFutureField': 'ignored',
    });
    expect(options.appName, 'Custom app');
    expect(options.fileSharing, isTrue);
    expect(options.injectPath, XSignInjectPath.rpath);
    expect(options.gameMode, isFalse);
    expect(options.removeProvisioning, isFalse);
    expect(options.ppqString, hasLength(6));
  });

  test('preserves original Codable wire keys and option collections', () {
    final options = XSignSigningOptions.fromJson({
      'matchCertificateAppID': true,
      'removeURLScheme': true,
      'experiment_supportLiquidGlass': true,
      'post_installAppAfterSigned': true,
      'identifiers': {'com.old.app': 'com.new.app'},
      'injectionFiles': ['/files/example.dylib'],
    });
    final json = jsonDecode(jsonEncode(options.toJson())) as Map;
    expect(json['matchCertificateAppID'], isTrue);
    expect(json['removeURLScheme'], isTrue);
    expect(json['experiment_supportLiquidGlass'], isTrue);
    expect(json['post_installAppAfterSigned'], isTrue);
    expect(json['identifiers']['com.old.app'], 'com.new.app');
    expect(json['injectionFiles'], ['/files/example.dylib']);
  });
}
