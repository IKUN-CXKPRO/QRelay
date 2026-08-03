# QRelay Implementation Reference

Use this reference as the compact implementation map. Consult `../../../docs/ARCHITECTURE.md` for rationale, package research, security policy, and release gates.

## Source Map

- `lib/core/transfer_protocol.dart`: QRTX v1 encoder, frame parser, CRC-32, SHA-256, single-session receiver, completion model, capability trust assessment, and typed exceptions.
- `lib/ui/theme.dart`: shared light/dark Material 3 tokens, semantic `QrxPalette`, and component themes.
- `lib/ui/theme_controller.dart`: persisted system/light/dark appearance selection exposed through the application scope.
- `lib/ui/components/`: mode selector, camera surface, QR preview, transfer progress, panels, and mobile/desktop responsive workspace.
- `lib/ui/ui.dart`: presentation-layer exports.
- `lib/features/send/` and `lib/features/receive/`: payload selection, QR carousel, supported-platform live scanning, manual frame fallback, progress, saving, and install handoff.
- `lib/features/updates/`: strict `qrelay.capability/1` validation, persistence, update center, and persistent trust warning.
- `test/transfer_protocol_test.dart`: protocol, integrity, malformed-input, and capability trust tests.
- `docs/ARCHITECTURE.md`: authoritative product architecture and platform matrix.
- `AGENTS.md`: repository-wide engineering constraints.

Keep app orchestration, file I/O, frame scheduling, scanner lifecycle, capability installation, and persistent settings outside the protocol file.

## QRTX v1 Snapshot

Represent every QR frame as exactly 16 `|`-separated ASCII fields:

```text
QRTX|1|transferId|index|totalFrames|kind|byteLength|sha256|crc32|fileName|mime|manifest|capVersion|capHash|signature|payload
```

Encode all binary and UTF-8 token fields as URL-safe Base64 without padding. Use canonical decimal integers, lowercase 64-character SHA-256 strings, and an 8-character IEEE CRC-32. Keep empty optional fields in place.

Use these constants and limits:

- Default raw chunk: 700 bytes.
- Defensive protocol frame maximum: 1,000,000; the current application quota is 64 MiB and 150000 frames.
- `transferId`: 8..64 URL-safe Base64 characters.
- MIME: 1..255 UTF-8 bytes.
- File name: 1..1024 UTF-8 bytes.
- Capability manifest: 1..255 UTF-8 bytes.
- Capability version: 1..128 UTF-8 bytes.

Repeat all metadata in every frame so a receiver can join a carousel at any point. Let frames arrive out of order. Treat an identical duplicate as idempotent and a same-index/different-content duplicate as an error. Assemble only after all indexes exist, then verify byte length and whole-payload SHA-256.

Do not mutate v1 field order or encoding. Add a protocol version and compatibility tests for incompatible changes.

## Core API

Create transfers with:

- `TransferEncoder.encodeText`
- `TransferEncoder.encodeFile`
- `TransferEncoder.encodeCapabilityPack`
- `TransferEncoder.encodeBytes`

Parse a single wire frame with `TransferFrame.parse`. Collect exactly one active transfer with `TransferReceiver.add` or `addFrame`. Read progress through `TransferProgress`; consume immutable bytes and metadata through `CompletedTransfer`.

Use the typed `TransferProtocolException` subclasses for user-safe error mapping. Do not catch all parsing failures and silently continue without metrics; rate-limit repeated scanner noise in the orchestration layer.

## Capability Trust

Treat the protocol trust result as one gate, not as a complete installer:

| Result | Transport-layer meaning | Application action |
| --- | --- | --- |
| `notApplicable` | Text or ordinary file | Preview/save only after normal safety checks |
| `trusted` | JSON object, hashes match, verifier accepts a trusted signer | Run strict schema and policy checks before activation |
| `untrusted` | Unsigned, verifier missing/fails, or signer unknown | Block until explicit risk acknowledgement; keep a persistent warning if activated |
| `modified` | Invalid JSON object, capability hash mismatch, or invalid signature | Reject activation and show a strong malicious-risk warning |

Inject a `CapabilitySignatureVerifier`; keep keys and algorithm policy in the application layer. The exact v1 signed bytes are UTF-8 JSON with fixed key order and no extra whitespace:

```json
{"manifest":"<manifest>","version":"<version>","hash":"<payload-sha256>"}
```

Prefer Ed25519 for the concrete verifier. Do not change signed bytes or add domain-separation bytes without a new protocol version.

The current receive flow does not inject a verifier and the current sender does not create signatures. Consequently, no received capability pack can currently be labeled trusted or official. Do not infer trust from the pack's self-declared publisher.

Allow only declarative, schema-known capability types and bounded embedded resources. Reject code, scripts, Wasm bytecode, native libraries, dynamic expressions, remote/absolute URIs, traversal, auto-open actions, and unknown fields.

Persist the active pack's trust state. While an untrusted pack is active, keep a non-dismissible top-level status warning after restart. A one-time dialog, toast, or SnackBar does not satisfy the requirement.

## Platform Adapter Matrix

| Platform | Live source | Required guard |
| --- | --- | --- |
| Android | `mobile_scanner` with bundled ML Kit | Never enable the unbundled/download-on-first-use flag |
| iOS | `mobile_scanner` | Add camera usage text and test on device |
| macOS | `mobile_scanner` | Add camera usage text and sandbox camera entitlement |
| Web | `mobile_scanner` with forced native `BarcodeDetector` | Use a secure context; unsupported browsers must fail clearly; never restore CDN fallback |
| Windows native | No stable live source | Do not instantiate `mobile_scanner`; expose honest fallback |
| Linux native | No stable live source | Do not instantiate `mobile_scanner`; expose honest fallback |

Keep native Windows/Linux send mode and the current manual-frame fallback working. Use a pure-Dart QR image decoder behind an adapter if implementing local image import. Use the installed offline Web/PWA build as the current live-camera fallback on those desktop operating systems.

Android release artifacts must not request `INTERNET`, `ACCESS_NETWORK_STATE`, legacy external-storage, or `READ_MEDIA_*` permissions. `CAMERA` and `REQUEST_INSTALL_PACKAGES` are the intentional product permissions; the latter exists only for an explicit APK handoff to Android's installer. Inspect the merged release APK because dependencies may contribute permissions.

Do not select `camera_windows` for live decoding until it exposes a correct frame stream. Do not infer live camera support from `flutter_zxing` desktop FFI declarations; its published README explicitly limits camera scanning to mobile.

## Application Installer Boundary

Treat APK, MSIX/EXE, DMG/PKG, AppImage/DEB, and similar installers as ordinary executable-risk files, never as capability packs. QRTX CRC/SHA proves only that received bytes match the displayed stream; it does not authenticate a publisher. Show a malicious-code warning, require an explicit action, and delegate signature verification and installation to the operating system. Never bypass platform signing or quarantine controls.

QRelay is Apache-2.0-licensed and uses direct sideloading rather than an app store. Commercial and closed-source derivative distribution is permitted when the license, change notices, and the QRelay/IKUN-CXKPRO attribution in `NOTICE` are preserved. Source availability permits modified builds; it does not make those builds trusted or allow capability packs to execute code.

## Offline Audit

Before claiming a release is fully offline:

1. Search source and generated Web assets for remote script, WASM, worker, telemetry, and model URLs.
2. Build Web with `flutter build web --no-web-resources-cdn`; verify `useLocalCanvasKit: true` in the generated bootstrap and keep external origins out of production `connect-src`. The local `blob:` scheme is required for reading user-selected files through `file_selector_web`.
3. Verify `QRelaySans` loads from the bundled Noto Sans SC font and Chinese text renders without Google Fonts fallback requests.
4. Treat dormant dependency URL strings as an audit signal, not proof of a request. Verify the forced native scanner backend and observe a clean offline network trace.
5. Verify the maintained PWA pre-cache or local secure static server; Flutter's generated service worker is deprecated.
6. Test Android's first scan in airplane mode after a fresh install.
7. Test Web from the supported clean-install state with network disabled and inspect all requests.
8. Verify that signature checks use only local keys and code.
9. Verify no QR payload can trigger URL opening, network fetches, executable launch, or remote resource resolution.

## Change Checklist

For protocol changes, update parser/serializer symmetry, compatibility behavior, malformed-input tests, README, architecture docs, and this reference.

For scanner changes, test lifecycle, permission denial, repeated events, unsupported-platform guards, optical performance, and offline dependency loading.

For capability changes, test all trust transitions, strict schema rejection, resource limits, persistent warnings, atomic activation, and rollback.

For UI changes, verify narrow mobile and wide desktop layouts, text containment, camera/error states, keyboard access, and stable QR dimensions.

Use `context.qrxPalette` in widgets. Light QR uses white canvas/dark modules; dark QR uses the shared near-black canvas/high-contrast green modules for text, files, and capability updates. Keep camera surfaces near-black, panels at 8px radius or less, and persist appearance only through `QrxThemeController` under `qrelay.themeMode.v1`.
