---
name: qrx-project
description: Maintain and extend the QRelay Flutter project for fully offline QR-based text, file, and declarative capability-pack transfer. Use when working on QRTX framing or integrity, send/receive workflows, camera and barcode plugins, Android/Web/macOS/Windows/Linux support, responsive Flutter UI, offline release behavior, capability trust warnings, tests, or project architecture.
---

# Work on QRelay

## Load Context

Read [references/architecture.md](references/architecture.md) before changing code. Read the repository's `docs/ARCHITECTURE.md` when changing protocol, platform support, offline behavior, storage, capability packs, or release claims.

Inspect the current tree, `pubspec.yaml`, `pubspec.lock`, affected platform manifests, and tests. Treat code and passing tests as implementation evidence; treat roadmap statements as requirements, not completed features.

## Preserve Boundaries

Keep protocol encoding, parsing, checksums, reassembly, and transport trust independent from Flutter UI and platform plugins.

Keep camera and still-image decoders behind frame-source adapters that emit decoded QRTX strings. Guard platform-specific scanner initialization so Windows and Linux builds do not invoke unsupported `mobile_scanner` APIs.

Keep the application fully offline after installation. Reject runtime CDN loads, model downloads, telemetry, remote configuration, network acknowledgements, and cloud signature verification.

Treat the project as Apache-2.0-licensed and directly sideloaded, not app-store distributed. Preserve `LICENSE`, `NOTICE`, and third-party notices in redistributions; the NOTICE keeps QRelay/IKUN-CXKPRO attribution without requiring derivative source disclosure. Do not equate source availability, a local build, or a QRTX hash with a trusted publisher signature.

Keep capability packs declarative and allowlisted. Never evaluate code, expressions, scripts, remote resources, executable files, or class names received by QR.

Keep platform application installers on the ordinary-file path. Require explicit risk confirmation and operating-system signature/install handling; never treat a QRTX hash as publisher identity.

## Change UI or Theme

Keep the three local appearance modes: follow system, light, and dark. Persist changes through `QrxThemeController`; never add a network-backed appearance or configuration source.

Use `context.qrxPalette` for semantic widget colors and define both light and dark values for every new token. Do not use the legacy light-only `QrxColors` constants in feature or component widgets.

Use the shared QR palette for every payload kind, including capability/update transfers. Light mode uses a white quiet zone with dark modules; dark mode uses the near-black QR canvas with high-contrast green modules. Camera canvases remain near-black. Any palette change requires optical testing because themed polarity can affect decoder reliability.

Keep cards and panels at no more than 8px corner radius. Use the shared rounded control tokens for inputs and buttons, and pill shapes only for compact status indicators. Verify warning contrast and text containment in both themes at narrow mobile and wide desktop widths.

## Change the Protocol

Preserve the QRTX v1 field order and canonical encodings for compatible changes. Introduce a new protocol version for any wire-incompatible change and retain an explicit compatibility policy.

Add deterministic tests before or with protocol changes. Cover corruption, malformed lengths and encodings, duplicate conflicts, metadata conflicts, resource limits, and capability trust transitions.

Enforce product-level frame and byte limits before retaining untrusted chunks. Do not treat the protocol's defensive maximum as a normal allocation target.

## Change Scanning or Platforms

Use `mobile_scanner` as the stable live-camera path only on Android, iOS, macOS, and Web.

For Android release builds, remove merged `INTERNET`, `ACCESS_NETWORK_STATE`, external-storage, and `READ_MEDIA_*` permissions. Keep camera access and the explicit APK-install handoff permission; inspect the final APK rather than trusting the source manifest alone.

Keep Android's ML Kit bundled. Vendor the Web decoder assets or deliberately require a supported native `BarcodeDetector`; verify from a clean offline browser profile in a secure context.

Build Web releases with `--no-web-resources-cdn`, verify local CanvasKit selection, and keep the production CSP free of external connection origins. Allow `blob:` in `connect-src` only for local object URLs created by `file_selector_web`, then inspect actual requests while disconnected.

Keep Chinese and Latin text on the bundled `QRelaySans` / Noto Sans SC asset, including its local `Roboto` fallback alias. Browser screenshots and console logs must show rendered glyphs without requests to `fonts.gstatic.com` or another font host.

Treat Windows/Linux native live scanning as unsupported until an adapter proves frame streaming, lifecycle handling, CI builds, and real-hardware performance. Provide honest fallback UI and keep send mode buildable.

Test camera permission denial, no-camera state, app pause/resume, camera switching, repeated detections, and scanner disposal on real supported devices.

## Change Capability Packs

Validate transport integrity before parsing capability JSON. Validate a strict schema, compatibility range, bounded resources, and local signature status before activation.

Map unsigned, unverifiable, or unknown-signer packs to `untrusted`; map invalid JSON, hash mismatch, or invalid signatures to `modified`. Reject modified packs by default.

Require explicit risk acknowledgement before activating an untrusted pack. Show a clear malicious-code/content warning on the update screen and a persistent top-level warning for as long as that pack remains active, including after restart.

Stage updates, activate atomically, and preserve a validated rollback version. Do not let a valid signature bypass the capability allowlist.

## Validate

Run:

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --no-web-resources-cdn
```

Run native platform builds on their matching host OS. Add real-device optical tests for changes to QR density, cadence, camera behavior, or offline Web packaging.

For theme changes, test preference persistence, semantic palette selection, dark warning contrast, and QR canvas/module contrast in both modes. Use Web development mode for rapid visual iteration, then defer release builds until a coherent batch is ready.

Use local rendering assets during hot-reload development so the offline CSP does not block Flutter's default CanvasKit CDN:

```bash
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 4176 --no-web-resources-cdn --no-pub
```

Update `README.md`, `docs/ARCHITECTURE.md`, `AGENTS.md`, and this skill when support claims or architectural invariants change.
