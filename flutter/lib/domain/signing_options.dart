import 'dart:math';

/// Persisted signing configuration mirrored from the original Options model.
/// Values are retained even when a particular platform adapter cannot apply
/// an iOS-only option.
enum XSignAppAppearance {
  defaultAppearance('default'),
  light('Light'),
  dark('Dark');

  const XSignAppAppearance(this.wireValue);
  final String wireValue;

  static XSignAppAppearance parse(Object? value) => values.firstWhere(
        (item) => item.wireValue == value,
        orElse: () => XSignAppAppearance.defaultAppearance,
      );
}

enum XSignMinimumAppRequirement {
  defaultRequirement('default'),
  v16('16.0'),
  v15('15.0'),
  v14('14.0'),
  v13('13.0'),
  v12('12.0');

  const XSignMinimumAppRequirement(this.wireValue);
  final String wireValue;

  static XSignMinimumAppRequirement parse(Object? value) => values.firstWhere(
        (item) => item.wireValue == value,
        orElse: () => XSignMinimumAppRequirement.defaultRequirement,
      );
}

enum XSignSigningOption {
  defaultOption('default'),
  onlyModify('onlyModify');

  const XSignSigningOption(this.wireValue);
  final String wireValue;

  static XSignSigningOption parse(Object? value) => values.firstWhere(
        (item) => item.wireValue == value,
        orElse: () => XSignSigningOption.defaultOption,
      );
}

enum XSignInjectPath {
  executablePath('@executable_path'),
  rpath('@rpath');

  const XSignInjectPath(this.wireValue);
  final String wireValue;

  static XSignInjectPath parse(Object? value) => values.firstWhere(
        (item) => item.wireValue == value,
        orElse: () => XSignInjectPath.executablePath,
      );
}

enum XSignInjectFolder {
  root('/'),
  frameworks('/Frameworks/');

  const XSignInjectFolder(this.wireValue);
  final String wireValue;

  static XSignInjectFolder parse(Object? value) => values.firstWhere(
        (item) => item.wireValue == value,
        orElse: () => XSignInjectFolder.frameworks,
      );
}

String _randomPpqString() {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final random = Random.secure();
  return List.generate(6, (_) => alphabet[random.nextInt(alphabet.length)]).join();
}

Map<String, String> _stringMap(Object? value) {
  if (value is! Map) return const {};
  return value.map((key, item) => MapEntry(key.toString(), item.toString()));
}

List<String> _stringList(Object? value) =>
    value is List ? value.whereType<String>().toList(growable: false) : const [];

bool _bool(Object? value, {bool fallback = false}) =>
    value is bool ? value : fallback;

/// Mirrors the original iOS signing-options JSON keys and default values.
class XSignSigningOptions {
  XSignSigningOptions({
    this.appName,
    this.appVersion,
    this.appIdentifier,
    this.appEntitlementsFile,
    this.matchCertificateAppId,
    this.appAppearance = XSignAppAppearance.defaultAppearance,
    this.minimumAppRequirement = XSignMinimumAppRequirement.defaultRequirement,
    this.signingOption = XSignSigningOption.defaultOption,
    this.injectPath = XSignInjectPath.executablePath,
    this.injectFolder = XSignInjectFolder.frameworks,
    String? ppqString,
    this.ppqProtection = false,
    this.dynamicProtection = false,
    Map<String, String>? identifiers,
    Map<String, String>? displayNames,
    List<String>? injectionFiles,
    List<String>? disInjectionFiles,
    List<String>? removeFiles,
    this.fileSharing = false,
    this.itunesFileSharing = false,
    this.proMotion = false,
    this.gameMode = false,
    this.ipadFullscreen = false,
    this.removeUrlScheme = false,
    this.removeProvisioning = false,
    this.changeLanguageFilesForCustomDisplayName = false,
    this.injectIntoExtensions = false,
    this.mergeEntitlements = false,
    this.experimentSupportLiquidGlass = false,
    this.experimentDisableLiquidGlass = false,
    this.experimentReplaceSubstrateWithEllekit = false,
    this.postInstallAppAfterSigned = false,
    this.postDeleteAppAfterSigned = false,
  })  : ppqString = ppqString ?? _randomPpqString(),
        identifiers = Map.unmodifiable(identifiers ?? const {}),
        displayNames = Map.unmodifiable(displayNames ?? const {}),
        injectionFiles = List.unmodifiable(injectionFiles ?? const []),
        disInjectionFiles = List.unmodifiable(disInjectionFiles ?? const []),
        removeFiles = List.unmodifiable(removeFiles ?? const []);

  final String? appName;
  final String? appVersion;
  final String? appIdentifier;
  final String? appEntitlementsFile;
  final bool? matchCertificateAppId;
  final XSignAppAppearance appAppearance;
  final XSignMinimumAppRequirement minimumAppRequirement;
  final XSignSigningOption signingOption;
  final XSignInjectPath injectPath;
  final XSignInjectFolder injectFolder;
  final String ppqString;
  final bool ppqProtection;
  final bool dynamicProtection;
  final Map<String, String> identifiers;
  final Map<String, String> displayNames;
  final List<String> injectionFiles;
  final List<String> disInjectionFiles;
  final List<String> removeFiles;
  final bool fileSharing;
  final bool itunesFileSharing;
  final bool proMotion;
  final bool gameMode;
  final bool ipadFullscreen;
  final bool removeUrlScheme;
  final bool removeProvisioning;
  final bool changeLanguageFilesForCustomDisplayName;
  final bool injectIntoExtensions;
  final bool mergeEntitlements;
  final bool experimentSupportLiquidGlass;
  final bool experimentDisableLiquidGlass;
  final bool experimentReplaceSubstrateWithEllekit;
  final bool postInstallAppAfterSigned;
  final bool postDeleteAppAfterSigned;

  static XSignSigningOptions defaults() => XSignSigningOptions();

  factory XSignSigningOptions.fromJson(Map<String, dynamic> json) {
    final defaults = XSignSigningOptions.defaults().toJson();
    final merged = <String, dynamic>{...defaults, ...json};
    return XSignSigningOptions(
      appName: merged['appName'] as String?,
      appVersion: merged['appVersion'] as String?,
      appIdentifier: merged['appIdentifier'] as String?,
      appEntitlementsFile: merged['appEntitlementsFile'] as String?,
      matchCertificateAppId: merged['matchCertificateAppID'] as bool?,
      appAppearance: XSignAppAppearance.parse(merged['appAppearance']),
      minimumAppRequirement:
          XSignMinimumAppRequirement.parse(merged['minimumAppRequirement']),
      signingOption: XSignSigningOption.parse(merged['signingOption']),
      injectPath: XSignInjectPath.parse(merged['injectPath']),
      injectFolder: XSignInjectFolder.parse(merged['injectFolder']),
      ppqString: merged['ppqString'] as String?,
      ppqProtection: _bool(merged['ppqProtection']),
      dynamicProtection: _bool(merged['dynamicProtection']),
      identifiers: _stringMap(merged['identifiers']),
      displayNames: _stringMap(merged['displayNames']),
      injectionFiles: _stringList(merged['injectionFiles']),
      disInjectionFiles: _stringList(merged['disInjectionFiles']),
      removeFiles: _stringList(merged['removeFiles']),
      fileSharing: _bool(merged['fileSharing']),
      itunesFileSharing: _bool(merged['itunesFileSharing']),
      proMotion: _bool(merged['proMotion']),
      gameMode: _bool(merged['gameMode']),
      ipadFullscreen: _bool(merged['ipadFullscreen']),
      removeUrlScheme: _bool(merged['removeURLScheme']),
      removeProvisioning: _bool(merged['removeProvisioning']),
      changeLanguageFilesForCustomDisplayName:
          _bool(merged['changeLanguageFilesForCustomDisplayName']),
      injectIntoExtensions: _bool(merged['injectIntoExtensions']),
      mergeEntitlements: _bool(merged['mergeEntitlements']),
      experimentSupportLiquidGlass:
          _bool(merged['experiment_supportLiquidGlass']),
      experimentDisableLiquidGlass:
          _bool(merged['experiment_disableLiquidGlass']),
      experimentReplaceSubstrateWithEllekit:
          _bool(merged['experiment_replaceSubstrateWithEllekit']),
      postInstallAppAfterSigned: _bool(merged['post_installAppAfterSigned']),
      postDeleteAppAfterSigned: _bool(merged['post_deleteAppAfterSigned']),
    );
  }

  Map<String, dynamic> toJson() => {
        'appName': appName,
        'appVersion': appVersion,
        'appIdentifier': appIdentifier,
        'appEntitlementsFile': appEntitlementsFile,
        'matchCertificateAppID': matchCertificateAppId,
        'appAppearance': appAppearance.wireValue,
        'minimumAppRequirement': minimumAppRequirement.wireValue,
        'signingOption': signingOption.wireValue,
        'injectPath': injectPath.wireValue,
        'injectFolder': injectFolder.wireValue,
        'ppqString': ppqString,
        'ppqProtection': ppqProtection,
        'dynamicProtection': dynamicProtection,
        'identifiers': identifiers,
        'displayNames': displayNames,
        'injectionFiles': injectionFiles,
        'disInjectionFiles': disInjectionFiles,
        'removeFiles': removeFiles,
        'fileSharing': fileSharing,
        'itunesFileSharing': itunesFileSharing,
        'proMotion': proMotion,
        'gameMode': gameMode,
        'ipadFullscreen': ipadFullscreen,
        'removeURLScheme': removeUrlScheme,
        'removeProvisioning': removeProvisioning,
        'changeLanguageFilesForCustomDisplayName':
            changeLanguageFilesForCustomDisplayName,
        'injectIntoExtensions': injectIntoExtensions,
        'mergeEntitlements': mergeEntitlements,
        'experiment_supportLiquidGlass': experimentSupportLiquidGlass,
        'experiment_disableLiquidGlass': experimentDisableLiquidGlass,
        'experiment_replaceSubstrateWithEllekit':
            experimentReplaceSubstrateWithEllekit,
        'post_installAppAfterSigned': postInstallAppAfterSigned,
        'post_deleteAppAfterSigned': postDeleteAppAfterSigned,
      };
}
