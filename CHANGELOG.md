# Changelog

All notable changes to **OpenNotch** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-12-10

### Added
- **Hardware-Exact Notch Geometry:** Resolves the MacBook's physical notch via `NSScreen.safeAreaInsets` and auxiliary top areas (`179 × 32 pt` on MacBook Air M4), remaining flush and invisible when idle.
- **Spotify Now Playing:** Zero-polling event-driven integration (`com.spotify.client.PlaybackStateChanged` + out-of-process `/usr/bin/osascript` with `1.5 s` timeout and circuit breaker), ImageIO `128×128 px` downsampled artwork cache (`2 MB` cap), centered transport controls, interactive progress scrubbing, and a 5-bar CoreAnimation GPU waveform.
- **Subtle Track-Change Pulse:** Artwork-only horizontal micro-breath (`+10 pt` per ear for `1.8 s` at exact `32 pt` height, zero downward drop or text).
- **Apple Silicon Telemetry:** Native Darwin/Mach CPU deltas (`host_processor_info`), Activity Monitor–aligned Memory (`host_statistics64`), Network TX/RX (`getifaddrs` on `en*`), Battery (`IOKit.ps`) with bespoke proportional micro-battery indicator, Thermal state, and a Metal-backed 60-second sparkline.
- **Unified Notifications:** Dual-source inbox supporting macOS Notification Center banners (`AXUIElement`) plus a zero-permission local IPC channel (`dev.fcojrdzs.notch.notify`) and CLI helper (`scripts/notch-notify.sh`).
- **Interactions & UX:** Hover expand, click/outside-click dismiss, two-finger horizontal trackpad swipe between views, global `⌥⌘N` Carbon hotkey, `Esc` / `⌘1–⌘3` / `Space` shortcuts, and native macOS **Launch at Login** (`SMAppService.mainApp`).
- **Distribution & Packaging:** Zero-Xcode Swift 6 build scripts (`bundle.sh`, `run.sh`, `test.sh`), reproducible Apple HIG squircle icon pipeline (`generate-icon.swift`), native DMG packager with SHA-256 checksums (`package-dmg.sh`), and automated GitHub Actions release workflow (`.github/workflows/release.yml`).
- **Testing:** 17 Swift Testing unit and seam integration tests across 4 suites.
