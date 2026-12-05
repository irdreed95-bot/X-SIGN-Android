import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/signing_options.dart';

/// Stores the same logical preference key used by the native implementation.
class XSignSigningOptionsStore {
  XSignSigningOptionsStore(this.preferences);

  static const storageKey = 'signing_options';
  final SharedPreferences preferences;

  Future<XSignSigningOptions> load() async {
    final raw = preferences.getString(storageKey);
    if (raw == null) {
      final defaults = XSignSigningOptions.defaults();
      await save(defaults);
      return defaults;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw const FormatException('Options must be an object.');
      return XSignSigningOptions.fromJson(
        Map<String, dynamic>.from(decoded),
      );
    } on FormatException {
      final defaults = XSignSigningOptions.defaults();
      await save(defaults);
      return defaults;
    } on TypeError {
      final defaults = XSignSigningOptions.defaults();
      await save(defaults);
      return defaults;
    }
  }

  Future<void> save(XSignSigningOptions options) async {
    await preferences.setString(storageKey, jsonEncode(options.toJson()));
  }
}
