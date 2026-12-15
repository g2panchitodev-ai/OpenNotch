# Changelog

All notable changes to **OpenNotch** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [0.2.0] - 2026-12-14

### Added
- **Sculptural Expanded Album Hero:** Enlarged expanded Spotify album cover (`68×68 pt`, continuous `15.5 pt` corners) with dynamic album-tinted ambient glow, directional specular rim, organic play/pause breathing scale (`accessibilityReduceMotion`-aware), hover micro-lift, and click-to-open Spotify.
- **Security Test Suite:** Added `SecurityHardeningTests` covering artwork URL allowlisting (`SEC-01`) and finite seek validation (`SEC-03`), bringing the suite to 20 Swift Testing checks across 5 suites.

### Changed
- **Centered 2-Column Expanded Architecture:** Unified horizontal grid rail (`earInset + 18 pt`) aligning top header controls with inner views, vertically centering the album artwork beside the full playback stack inside a sleeker `416×178 pt` capsule.
- **Retina Artwork Quality:** Increased ImageIO thumbnail downsampling from `128 px` to `160 px` while preserving the `2 MB` cache cap.
- **Documentation & Showcase:** Added Security & Privacy transparency FAQ, minimalist light `.dmg` direct download CTA, and updated ambient/expanded Retina previews in `README.md`.

### Security
- **`SEC-01`:** Enforced strict `HTTPS`-only scheme, boundary-safe Spotify CDN host allowlist (`scdn.co`, `spotifycdn.com`), rejection of embedded credentials and non-`443` ports, `Content-Type: image/*` check, and `5 MB` max payload cap in `ArtworkCacheService`.
- **`SEC-03`:** Added explicit `isFinite` guard before formatting seek position in `SpotifyService`.
- **`SEC-05`:** Pinned GitHub Actions (`actions/checkout`, `softprops/action-gh-release`) to immutable 40-character commit SHAs in `.github/workflows/release.yml`.

## [0.1.0] - 2026-12-10

### Added
- **Hardware-Exact Notch Geometry:** Resolves the MacBook's physical notch via `NSScreen.safeAreaInsets` and auxiliary top areas, remaining flush and invisible when idle.
- **Spotify Now Playing:** Zero-polling event-driven integration (`com.spotify.client.PlaybackStateChanged` + out-of-process `/usr/bin/osascript` with `1.5 s` timeout and circuit breaker), ImageIO `128×128 px` downsampled artwork cache (`2 MB` cap), centered transport controls, interactive progress scrubbing, and a 5-bar CoreAnimation GPU waveform.
- **Subtle Track-Change Pulse:** Artwork-only horizontal micro-breath (`+10 pt` per ear for `1.8 s` at exact `32 pt` height, zero downward drop or text).
- **Apple Silicon Telemetry:** Native Darwin/Mach CPU deltas (`host_processor_info`), Activity Monitor–aligned Memory (`host_statistics64`), Network TX/RX (`getifaddrs` on `en*`), Battery (`IOKit.ps`) with bespoke proportional micro-battery indicator, Thermal state, and a Metal-backed 60-second sparkline.
- **Unified Notifications:** Dual-source inbox supporting macOS Notification Center banners (`AXUIElement`) plus a zero-permission local IPC channel (`dev.opennotch.notify`) and CLI helper (`scripts/notch-notify.sh`).
- **Interactions & UX:** Hover expand, click/outside-click dismiss, two-finger horizontal trackpad swipe between views, global `⌥⌘N` Carbon hotkey, `Esc` / `⌘1–⌘3` / `Space` shortcuts, and native macOS **Launch at Login** (`SMAppService.mainApp`).
- **Distribution & Packaging:** Zero-Xcode Swift 6 build scripts (`bundle.sh`, `run.sh`, `test.sh`), reproducible Apple HIG squircle icon pipeline (`generate-icon.swift`), native DMG packager with SHA-256 checksums (`package-dmg.sh`), and automated GitHub Actions release workflow (`.github/workflows/release.yml`).
- **Testing:** 17 Swift Testing unit and seam integration tests across 4 suites.
