import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:x_sign/data/xsign_signing_options_store.dart';
import 'package:x_sign/domain/signing_options.dart';

void main() {
  test('creates defaults on first load and persists changes', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final store = XSignSigningOptionsStore(preferences);
    final defaults = await store.load();
    expect(defaults.ppqString, hasLength(6));

    final changed = XSignSigningOptions.fromJson({
      ...defaults.toJson(),
      'appName': 'Signed copy',
      'fileSharing': true,
    });
    await store.save(changed);
    final loaded = await store.load();
    expect(loaded.appName, 'Signed copy');
    expect(loaded.fileSharing, isTrue);
  });

  test('merges older partial preference JSON without dropping defaults', () async {
    SharedPreferences.setMockInitialValues({
      XSignSigningOptionsStore.storageKey: jsonEncode({
        'appName': 'Old saved value',
        'gameMode': true,
      }),
    });
    final preferences = await SharedPreferences.getInstance();
    final loaded = await XSignSigningOptionsStore(preferences).load();
    expect(loaded.appName, 'Old saved value');
    expect(loaded.gameMode, isTrue);
    expect(loaded.fileSharing, isFalse);
    expect(loaded.injectFolder, XSignInjectFolder.frameworks);
  });
}
