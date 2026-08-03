# QRelay Third-Party Notices

This file records the third-party material identified in the QRelay source tree
and in `pubspec.lock` as audited on 2026-08-04. It is an engineering license
inventory, not legal advice and not a guarantee that no third-party right can
ever be asserted.

QRelay itself is licensed under the Apache License 2.0. See `LICENSE` and
`NOTICE`. Third-party components remain under their own licenses.

## Distribution requirements

- Preserve `LICENSE`, `NOTICE`, this file, and the complete license registry
  produced by Flutter in every source or binary distribution.
- Preserve each dependency's copyright notice and license text. The package
  `LICENSE` files in the resolved Pub cache are authoritative; this inventory
  does not replace them.
- Preserve `assets/fonts/OFL.txt` with the bundled Noto Sans SC font. The font
  may be embedded in commercial software, but may not be sold by itself and
  modified versions may not use the Reserved Font Name `Source` without
  permission.
- A release pipeline must regenerate its notice bundle after any dependency
  change. `pubspec.lock`, Gradle, CocoaPods, and platform toolchain resolutions
  can change independently.

## Bundled fonts, icons, and images

| Material | Source and license | Notes |
| --- | --- | --- |
| `assets/fonts/NotoSansSC-VariableFont_wght.ttf` | Noto Sans SC / Source Han Sans, SIL Open Font License 1.1; copyright 2014-2021 Adobe, Reserved Font Name `Source` | Full text is retained in `assets/fonts/OFL.txt`. The local `Roboto` family declaration points to this same file and does not add another font. |
| Flutter Material Icons | Flutter SDK material font artifact, Apache License 2.0 | Included because `uses-material-design` is enabled. The SDK copy carries `MaterialIcons_LICENSE.txt`. |
| Platform launcher icons and Web favicon | Flutter application templates, BSD-3-Clause | Android, iOS, and Web hashes were matched against the installed Flutter stable templates during this audit. Replace these defaults with project-owned artwork before making a distinctive branding claim. |
| `docs/images/qrelay-light.png` and `qrelay-dark.png` | Project screenshots | Captured from QRelay's local Web UI; they contain no external photographic or illustration asset. |

No stock photographs, externally sourced illustrations, remote font files, or
runtime CDN assets were found in the checked source tree. The UI otherwise uses
Flutter's compiled Material icon glyphs and code-drawn shapes.

## Locked Dart and Flutter packages

The following versions come from `pubspec.lock`. `direct`, `transitive`, and
development packages are all included so the inventory also covers tests and
release tooling that may be redistributed with source archives.

### BSD-3-Clause

```text
args 2.7.0
async 2.13.1
boolean_selector 2.1.2
characters 1.4.1
code_assets 1.2.1
collection 1.19.1
cross_file 0.3.5+4
crypto 3.0.7
ffi 2.2.0
ffi_leak_tracker 0.1.2
file 7.0.1
file_selector 1.1.0
file_selector_ios 0.5.3+5
file_selector_linux 0.9.4
file_selector_macos 0.9.5
file_selector_platform_interface 2.7.0
file_selector_web 0.9.5
file_selector_windows 0.9.3+5
flutter_lints 6.0.0
hooks 2.0.2
http 1.6.0
http_parser 4.1.2
intl 0.20.2
jni 1.0.3
jni_flutter 1.0.2
jni_util 1.0.0
leak_tracker 11.0.2
leak_tracker_flutter_testing 3.0.10
leak_tracker_testing 3.0.2
lints 6.1.0
logging 1.3.0
matcher 0.12.19
meta 1.18.0
mobile_scanner 7.4.0
objective_c 9.5.0
open_filex 4.7.0
package_config 3.0.0
package_info_plus 10.2.1
package_info_plus_platform_interface 4.1.0
path 1.9.1
path_provider 2.1.6
path_provider_android 2.3.1
path_provider_foundation 2.6.0
path_provider_linux 2.2.2
path_provider_platform_interface 2.1.3
path_provider_windows 2.3.0
platform 3.1.6
plugin_platform_interface 2.1.8
pub_semver 2.2.0
qr 3.0.2
qr_flutter 4.1.0
record_use 0.6.0
shared_preferences 2.5.5
shared_preferences_android 2.4.27
shared_preferences_foundation 2.5.6
shared_preferences_linux 2.4.1
shared_preferences_platform_interface 2.4.2
shared_preferences_web 2.4.3
shared_preferences_windows 2.4.1
source_span 1.10.2
stack_trace 1.12.1
stream_channel 2.1.4
string_scanner 1.4.1
term_glyph 1.2.2
test_api 0.7.11
typed_data 1.4.0
vector_math 2.2.0
vm_service 15.2.0
web 1.1.1
win32 6.3.0
xdg_directories 1.1.0
```

Flutter SDK components `flutter`, `flutter_localizations`, `flutter_test`,
`flutter_web_plugins`, and `sky_engine` are also distributed under the Flutter
BSD-3-Clause license. Their copyright notice is `Copyright 2014 The Flutter
Authors. All rights reserved.`

Notable package-specific notices include:

- `mobile_scanner`: Copyright 2022 Julian Steenbakker.
- `qr_flutter`: Copyright 2020 Luke Freeman.
- `qr`: Copyright 2014 the Dart QR project authors.
- `open_filex`: Copyright 2018 crazecoder.
- `ffi_leak_tracker`: Copyright 2026 Halil Durmus.
- `package_info_plus` and its platform interface include Chromium Authors
  copyright notices.
- Dart and Flutter maintained packages retain their respective Dart project
  authors or Flutter Authors notices in their package `LICENSE` files.

### Apache-2.0

```text
clock 1.1.2
fake_async 1.3.3
material_color_utilities 0.13.0
```

The full Apache License 2.0 text is also present in the repository's `LICENSE`.
These packages do not transfer ownership of their code to the QRelay project.

### MIT

```text
yaml 3.1.3 - Copyright 2014 the Dart project authors; Copyright 2006 Kirill Simonov
```

Its MIT license text requires the copyright and permission notices to be
included in copies or substantial portions.

### Compound license

`file_selector_android 0.5.2+9` is primarily Flutter BSD-3-Clause and includes
`aFileChooser`, copyright 2011-2013 Paul Burke, under Apache-2.0. Its complete
230-line package `LICENSE` must be retained verbatim in generated notices.

## Native and toolchain dependencies

The Pub lockfile is not a complete inventory of native binaries pulled by
Gradle, CocoaPods, Xcode, CMake, or the Flutter engine. In particular:

- `mobile_scanner 7.4.0` selects bundled
  `com.google.mlkit:barcode-scanning:17.3.0` on Android, plus AndroidX Camera
  1.6.1 and Kotlin coroutines 1.11.0. AndroidX and Kotlin artifacts are
  generally Apache-2.0; the Google ML Kit binary is additionally governed by
  the applicable Google ML Kit and Google APIs terms. Do not switch to the
  dynamically downloaded ML Kit variant.
- Apple Vision and AVFoundation are operating-system frameworks and are not
  vendored in this source tree.
- The Web implementation is configured to require the browser's native
  `BarcodeDetector`; no ZXing JavaScript or WASM payload was found in this
  source tree. If a later release vendors ZXing, its notices must be added.

Before publishing a binary release, resolve each native dependency on the
target host, generate a Software Bill of Materials or equivalent dependency
report, retain all generated license notices, and inspect the final artifact.
This audit deliberately did not run a native or release build, so it cannot
certify the licenses of artifacts that have not yet been resolved.

## Audit limitations

License compatibility does not by itself clear trademarks, patents, privacy
rights, export rules, or the provenance of future user-contributed material.
The `QRelay` name and generated branding should be checked against relevant
trademark registers before commercial use. Keep evidence that future
screenshots, logos, copy, fonts, and generated media were created for this
repository or were obtained under compatible terms.
