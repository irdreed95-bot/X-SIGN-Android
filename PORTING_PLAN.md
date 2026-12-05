# X-SIGN Flutter/Dart Port

Target branch: `flutter-dart-port`  
Source baseline: `main` (kept unchanged)

## Verified source inventory

- 655 tracked files in the original repository snapshot, including 215 Swift source files.
- Main iOS application: `Feather/`.
- Native subsystems include catalogue/source loading, downloads, Core Data persistence, certificate storage and inspection, IPA/archive handling, signing and tweak configuration, local signing/OTA services, update policy, and push notifications.
- The original UI has Today, Games, Apps/Sources, Signing Library, Search, and Settings tabs; certificates are an additional screen.
- Original app icon: `Feather/Resources/Assets.xcassets/AppIcon.appiconset/xsign.png`.

## Porting rules

1. Do not alter or delete the original Swift/Xcode source tree.
2. Port behavior from source, not by renaming files or generating placeholder screens.
3. Preserve existing tab identifiers, dashboard JSON keys, URL validation, source selection rules, persistence semantics, and Arabic labels.
4. Keep platform-specific operations behind explicit Dart service interfaces and native platform adapters.
5. Mark a feature incomplete until its Dart implementation and platform adapter are both present and covered by tests.
6. Do not claim APK/IPA artifacts exist until a real build has completed and the artifact has been checked.

## Platform reality

The iOS implementation contains Apple-only capabilities (Keychain/Security, Core Data, UIKit file import, iOS app installation, provisioning profiles, and Mach-O/IPA processing). A Flutter UI can be shared, but those capabilities cannot be made identical on Android by changing Swift to Dart. Each needs a supported Android equivalent or a clearly scoped platform limitation. The iOS build still requires macOS/Xcode and appropriate signing configuration.

## Work completed on this branch

- Added the Flutter package manifest and dependencies for HTTP and persistent preferences.
- Ported dashboard/source/section/signing-library models and the original tab identifiers/default order in `flutter/lib/domain/dashboard_models.dart`.
- Ported public REST catalogue parsing and normalization in `flutter/lib/domain/xsign_rest_source.dart`, including safe URL checks, hidden/paid filtering, release links, duplicate detection, numeric app/game types, and content-range pagination checks.
- Added typed catalogue app, release, and category models in `flutter/lib/domain/catalog_models.dart`.
- Added persistent source management and refresh behavior in `flutter/lib/data/xsign_source_service.dart`. A failed refresh retains and returns the last valid cached catalogue instead of replacing it with partial data; large catalogue snapshots are gzip-compressed before preference storage.
- Ported the protected official catalogue endpoint in `flutter/lib/domain/catalogue_endpoint.dart`; the official AltStore-format feed and the enabled Minoa combined feed are seeded automatically, fetched without REST pagination assumptions, cached, and protected from user deletion. Numeric app/game type mapping is preserved for the combined feed.
- Ported the original imported-app, signed-app, certificate metadata, and source-provenance record shapes in `flutter/lib/domain/library_models.dart`.
- Added a JSON-backed library store in `flutter/lib/data/xsign_library_store.dart`, including imported/signed records, certificate metadata, provenance, and the original nullification behavior when a certificate is deleted.
- Added a platform-secure certificate password store in `flutter/lib/data/xsign_certificate_secret_store.dart`, separate from ordinary preferences, with validation and tests.
- Added file-picker and private-directory adapters in `flutter/lib/data/xsign_private_file_store.dart` to copy IPA/P12/provisioning/tweak files into the app sandbox, verify file type/size, preserve the user's original file, and restrict deletion to the private store.
- Ported certificate eligibility and preferred/bundle-compatible selection rules in `flutter/lib/domain/certificate_selection.dart`.
- Ported the original signing-options defaults and JSON wire keys in `flutter/lib/domain/signing_options.dart`, with a SharedPreferences store in `flutter/lib/data/xsign_signing_options_store.dart`.
- Added a Flutter navigation/catalogue UI in `flutter/lib/main.dart` with Today/Games/Apps/Search/Signing tabs, deduplicated multi-source app lists, lazy list rendering for large catalogues, catalogue details, a Settings-based source manager, and a library view backed by persisted imported/signed records. Signing/import/install operations are deliberately marked incomplete rather than simulated.
- Reused the exact original icon blob at `flutter/assets/xsign.png`.
- Added GitHub Actions analysis, unit/widget tests, Android debug APK build, and APK artifact workflow at `.github/workflows/flutter-port.yml`.
- Added an Android emulator launch smoke test at `flutter/integration_test/app_launch_test.dart` to catch the black-screen/early-exit behavior shown in the supplied recording.
- Changed app startup to render a branded bootstrap immediately and show a retryable error screen if platform storage initialization fails, instead of leaving Android on a blank launch window.
- Kept the generated Gradle `namespace` and `MainActivity.kt` package unchanged while setting only the installed `applicationId` to `com.xsign.app`. Android resolves relative manifest activity names against the namespace; the supplied recording still requires emulator/logcat validation before its actual launch failure can be identified.
- Added domain, data-service, options-store, library-store, and widget tests. Remote Flutter analysis and test jobs have passed for the source, catalogue, options, library-model, library-store, navigation, secure-secret-store, and private-file-store slices. The certificate-selection tests are included in the latest remote analysis/test run.

## Remaining port stages

- [ ] Reconcile all remote dashboard, source-selection, update, and protected-source policy models against the complete Swift definitions.
- [ ] Port the complete Today editorial feed, app-store metadata, categories, app details, and search behavior.
- [ ] Port settings/options screens and all settings migrations (the underlying options model/store is in place).
- [ ] Complete imported/signed-app and certificate persistence, including certificate parsing and end-to-end private file lifecycle (metadata records/store, secure password storage, and safe file-copy primitives are in place).
- [ ] Port downloads, archive inspection, certificate parsing, and signing workflows behind platform interfaces.
- [ ] Implement Android-native package inspection/signing/install adapters and clearly document features that cannot be reproduced on Android.
- [ ] Rebuild the remaining screens and match original visual design, typography, spacing, navigation, and interactions.
- [ ] Verify the Android emulator launch smoke test and resolve any startup/rendering failure it exposes.
- [ ] Add broader integration tests and verify release builds.
- [ ] Produce and validate an APK. Produce an IPA on macOS/Xcode with the required signing assets.

## Build status

No APK or IPA has been produced or verified yet. The current branch is an actively tested port in progress, not a release-ready replacement for the original iOS app.
