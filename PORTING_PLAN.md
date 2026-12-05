# X-SIGN Flutter/Dart Port

Target branch: `flutter-dart-port`  
Source baseline: `main` (kept unchanged)

## Verified source inventory

- 655 tracked files in the repository snapshot.
- 215 Swift source files.
- Main iOS application: `Feather/`.
- Native subsystems include catalog/source loading, downloads, Core Data persistence, certificate storage and inspection, IPA/archive handling, signing and tweak configuration, local signing/OTA services, update policy, and push notifications.
- The iOS UI has tabs for Today, Games, Apps/Sources, Signing Library, Search, and Settings; certificates are an additional screen.
- Existing branding resources include `Feather/Resources/Assets.xcassets/AppIcon.appiconset/xsign.png`.
- The original project uses SwiftUI/UIKit, Core Data, Network, Security, CryptoKit, BackgroundTasks, WebKit, Vapor, Zsign, AltSourceKit, NimbleViews, Nuke, ZIPFoundation, and other Apple-specific APIs.

## Porting rules

1. Do not alter or delete the original Swift/Xcode source tree.
2. Port behavior from source, not by renaming files or generating placeholder screens.
3. Preserve existing tab identifiers, dashboard JSON keys, URL validation, source selection rules, persistence semantics, and visible Arabic labels.
4. Keep platform-specific operations behind explicit Dart service interfaces and native platform adapters.
5. Mark a feature incomplete until its Dart implementation and platform adapter are both present and covered by tests.
6. Do not claim APK/IPA artifacts exist until a real build has completed and the artifact has been checked.

## Platform reality

The iOS implementation contains Apple-only capabilities (Keychain/Security, Core Data, UIKit file import, iOS app installation, provisioning profiles, and Mach-O/IPA processing). A Flutter UI can be shared, but those capabilities cannot be made identical on Android by changing Swift to Dart. Each needs a supported Android equivalent or a clearly scoped platform limitation. The iOS build still requires macOS/Xcode and valid signing configuration.

## Work completed in this branch

- Created a Flutter package manifest under `flutter/`.
- Began the domain-model port in `flutter/lib/domain/dashboard_models.dart`, covering managed sources, dashboard sections, signing-library metadata, dashboard decoding, and the original tab IDs/default order.
- The original Swift files remain untouched.

## Remaining port stages

- [ ] Reconcile all dashboard and remote-policy models against the complete Swift definitions.
- [ ] Port catalog normalization, pagination, caching, and source-selection rules.
- [ ] Port settings/options persistence and migration.
- [ ] Port downloads, archive inspection, certificate metadata, and signing workflows behind platform interfaces.
- [ ] Rebuild all SwiftUI screens in Flutter and match the original assets, typography, spacing, navigation, and interactions.
- [ ] Implement and test Android-native adapters; document iOS-only functionality that cannot be reproduced on Android.
- [ ] Add unit/widget/integration tests and run formatting, analysis, and platform builds.
- [ ] Produce and validate APK; produce IPA on macOS/Xcode with the required signing assets.
