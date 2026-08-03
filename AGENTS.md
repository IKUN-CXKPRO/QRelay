# QRelay Agent Guide

These instructions apply to the whole repository.

## Start Here

1. Read `skills/qrx-project/SKILL.md`.
2. Read `skills/qrx-project/references/architecture.md` for implementation invariants.
3. Read `docs/ARCHITECTURE.md` before changing protocol, scanning, platform, offline, storage, or capability-pack behavior.
4. Inspect the current files and tests. Do not assume the scaffold or a document is newer than the code.

## Product Contract

- Keep one Flutter codebase for Android, Web, macOS, Windows, and Linux. Preserve iOS unless the user explicitly removes it.
- Keep installed-app operation fully offline. Do not add runtime CDN loads, telemetry, remote configuration, cloud verification, accounts, or network transport.
- Treat all QR strings, imported images, file names, MIME values, files, and capability JSON as hostile input.
- Keep the optical transport one-way. Do not silently add a network acknowledgement channel.
- State platform support honestly. `mobile_scanner` supports Android, iOS, macOS, and Web, not Windows or Linux.
- Guard scanner initialization by platform. Unsupported native targets must remain buildable and show a deliberate fallback instead of crashing.

## Protocol Rules

- Keep pure protocol work in `lib/core/transfer_protocol.dart`; do not import Flutter or platform plugins there.
- Preserve QRTX v1's 16-field wire format. Any incompatible field, encoding, checksum, or signature-message change requires a new protocol version and compatibility tests.
- Preserve URL-safe unpadded Base64, per-frame IEEE CRC-32, whole-payload SHA-256, out-of-order collection, idempotent duplicates, and conflicting-duplicate rejection.
- Enforce application-level byte/frame limits before accumulating untrusted sessions. The protocol's 1,000,000-frame ceiling is not a product quota.
- Add deterministic tests for every protocol or trust-state change, including malformed and adversarial inputs.

## Capability Packs

- Interpret a capability pack only as declarative JSON and bounded embedded resources.
- Never accept Dart, JavaScript, Wasm bytecode, native libraries, shell commands, executable files, dynamic expressions, reflection targets, remote URLs, or path traversal.
- Validate a strict allowlist schema after transport integrity succeeds and before preview or activation.
- Use a local verifier and a compiled-in trust store for optional signatures. Prefer Ed25519 when the verifier is implemented; do not invent cryptography.
- Treat unsigned, unverifiable, and unknown-signer packs as `untrusted`. Treat invalid JSON, hash mismatch, or invalid signature as `modified`.
- Reject `modified` packs by default. Allow `untrusted` activation only after an explicit risk acknowledgement.
- Show this meaning in the update UI for every untrusted or modified pack: "Unsigned or unverified; it may contain malicious code or content."
- Keep a persistent top-level warning while an untrusted pack is active. Persist it across restart; a one-time dialog or SnackBar is insufficient.
- Stage, validate, and atomically activate packs. Preserve the previous validated version for rollback.

## Platform Rules

- Android: keep ML Kit bundled. Never enable `dev.steenbakker.mobile_scanner.useUnbundled=true`.
- Android release: remove dependency-injected `INTERNET`, `ACCESS_NETWORK_STATE`, external-storage, and `READ_MEDIA_*` permissions in the merged manifest. Keep `REQUEST_INSTALL_PACKAGES` only for the explicit APK handoff flow; debug/profile may retain Flutter's development networking permission.
- Web: vendor every scanner JS/WASM/worker asset or require a verified native `BarcodeDetector`. Never rely on jsDelivr, unpkg, or another CDN. Test offline from a clean browser profile in a secure context.
- Web text: keep `QRelaySans` and the local `Roboto` fallback alias backed by the bundled Noto Sans SC asset. Do not remove them or switch to an online/system-only fallback; verify Chinese glyphs render with no font-host requests.
- Build Web releases with `flutter build web --no-web-resources-cdn`; the Flutter 3.44 default allows CDN CanvasKit. Verify generated `useLocalCanvasKit: true`, keep scripts/resources self-only, and remove broad `ws:`/`wss:` connect allowances from the production CSP. `connect-src` may include `blob:` only because `file_selector_web` reads user-selected local files through object URLs.
- Do not rely indefinitely on Flutter's generated service worker; it is deprecated. Own and test the PWA pre-cache or local secure static-serving strategy before promising offline desktop fallback.
- macOS/iOS: maintain camera usage descriptions and macOS camera sandbox entitlement.
- Windows: do not claim live native scanning through `camera_windows`; its current release does not expose image streaming.
- Linux: do not promote an unmaintained capture package to the stable path without a real prototype, frame-stream proof, CI, and hardware tests.
- Prefer a pure-Dart still-image decoder for Windows/Linux import fallback. Keep decoder choice behind an adapter.

## UI and Storage

- Keep `lib/ui/` presentation-focused and reuse its theme, panel, responsive workspace, QR preview, camera, and progress components.
- Preserve the persisted `system` / `light` / `dark` appearance modes. Read semantic colors from `context.qrxPalette`; do not add light-only `QrxColors` references in widgets.
- Keep light-theme QR surfaces white with dark modules. In dark mode use the shared near-black QR canvas and high-contrast green modules, including capability/update transfers. Keep camera preview surfaces deliberately near-black.
- Keep cards and panels at 8px radius or less. Rounded controls may use the shared 10-12px control tokens and status badges may be pill-shaped.
- Design mobile first, then verify the two-pane desktop layout. Keep controls stable in size and prevent text overlap at narrow widths.
- Request permissions only when entering receive mode. Handle denied, restricted, missing-camera, paused, and resumed states explicitly.
- Never auto-open a received URL or file. Save only after integrity verification and explicit user action.
- Keep application installers separate from capability packs. Treat APK, MSIX/EXE, DMG/PKG, AppImage/DEB, and similar files as executable-risk ordinary files; warn clearly and hand them only to the operating system's signature/install flow after explicit action.
- Never present QRTX SHA-256 as publisher authentication for an installer.
- Treat direct sideloading as the release model. The project is open source, but source availability or a locally modified signature does not make a binary trusted.
- Sanitize incoming file names to a basename and reject separators, traversal, absolute paths, and platform device names.

## Validation

Run after relevant changes:

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --no-web-resources-cdn
```

Run platform builds on their native hosts. Add real-device optical tests for scanner or frame-timing changes. A widget test cannot validate camera focus, refresh-rate aliasing, permissions, or offline Web assets.

Do not edit generated registrants, ephemeral Flutter files, build output, or dependency caches by hand. Do not rerun `flutter create .` over the project. Update `docs/ARCHITECTURE.md` and the project skill whenever an architectural invariant changes.
