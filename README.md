<p align="center">
  <img src="public/hero-light.png" width="100%" alt="OpenNotch — Native macOS Dynamic Island for MacBook" />
</p>

<p align="center">
  <a href="#download--install">Download</a>
  &nbsp;·&nbsp;
  <a href="#build-from-source-no-xcode-required">Build from Source</a>
  &nbsp;·&nbsp;
  <a href="#controls--gestures">Controls</a>
  &nbsp;·&nbsp;
  <a href="#local-notification-channel-api">Notification API</a>
  &nbsp;·&nbsp;
  <a href="#notchcore-public-swift-api">NotchCore</a>
  &nbsp;·&nbsp;
  <a href="#architecture">Architecture</a>
  &nbsp;·&nbsp;
  <a href="#license">License</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15.0%2B-111111?style=flat-square&logo=apple&logoColor=white" alt="macOS 15+" />
  <img src="https://img.shields.io/badge/Swift-6.0%2B-D74E09?style=flat-square&logo=swift&logoColor=white" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Dependencies-0-18181B?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Xcode-Not%20Required-18181B?style=flat-square" alt="No Xcode Required" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial%201.0.0-D74E09?style=flat-square" alt="PolyForm Noncommercial 1.0.0" /></a>
</p>

---

## Overview

**OpenNotch** turns your MacBook's physical camera notch into a quiet, hardware-merged multimodal Dynamic Island built exclusively with **Swift 6, SwiftUI, AppKit, Darwin/Mach, IOKit, and CoreAnimation** — zero Electron, zero WebViews, zero third-party packages, and **no Xcode required** to build or test.

### Key Highlights
- **Exact Hardware Geometry:** Automatically resolves your Mac's exact notch dimensions via `NSScreen.safeAreaInsets` and `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` (e.g. `179 × 32 pt` on MacBook Air M4) and stays flush with the hardware when idle.
- **Minimalist Apple Aesthetic:** Pure OLED obsidian (`#000000`) silhouette with concave bezel fillets, centered floating Spotify transport controls, subtle 5-bar CoreAnimation GPU waveform, bespoke proportional micro-battery glyph, and WCAG AA/AAA dark contrast.
- **Subtle Track-Change Pulse:** Switching tracks while closed breathes horizontally by `+10 pt` per ear for `1.8 s` at the exact hardware notch height (`32 pt`) — displaying only the new album cover and waveform with zero downward drop or text clutter.
- **Apple Silicon Telemetry:** Real-time CPU (`host_processor_info` deltas), Memory (`host_statistics64`, Activity Monitor formula), Network (`getifaddrs` on active `en*`), Battery (`IOKit.ps`), and Thermal state with a Metal-backed 60-second sparkline.
- **Unified Notifications:** Captures macOS Notification Center banners via `AXUIElement` (optional Accessibility permission) and exposes an instant zero-permission local notification channel (`dev.fcojrdzs.notch.notify`) + CLI tool (`scripts/notch-notify.sh`).
- **Engineered for Minimal Footprint:** Verified on MacBook Air M4 (`macOS 15.7.3`):

| Metric | Measured (Release Build) |
| :--- | :--- |
| **App Bundle Size (`dist/OpenNotch.app`)** | `~1.3 MB` (`~764 KB` stripped `arm64` binary + 10-density `.icns`) |
| **Physical Memory Footprint (`footprint`)** | `~18–19 MB` |
| **Steady-State Idle CPU** | `0.0%` (adaptive telemetry paused when dormant, CoreAnimation GPU equalizer) |
| **External Dependencies** | `0` |

---

## Download & Install

> **For everyone (no Terminal or Xcode required)** — requires **macOS 15.0 (Sequoia)** or later on Apple Silicon.

1. Download **`OpenNotch-0.1.0-arm64.dmg`** from **[GitHub Releases](https://github.com/g2panchitodev-ai/OpenNotch/releases/latest)**.
2. Double-click the `.dmg` and drag **OpenNotch** into your **Applications** folder.
3. Open **OpenNotch** from Applications *(or Spotlight)*.
4. *(Optional)* Click the monochrome notch icon in your Menu Bar to enable **Abrir al iniciar sesión** (*Launch at Login*).

### First Launch Note (Unsigned Indie Build)
Because OpenNotch is currently distributed outside the Mac App Store without a paid Apple Developer notarization certificate, macOS Gatekeeper shows a one-time warning on first launch:
- Open **System Settings → Privacy & Security**, scroll down to *"OpenNotch was blocked"*, click **Open Anyway**, and confirm **Open**.
- *(Optional integrity check before opening)*:
  ```bash
  shasum -a 256 -c OpenNotch-0.1.0-arm64.dmg.sha256
  ```

---

## Build from Source (No Xcode Required)

### Prerequisites
- **macOS 15.0 (Sequoia)** or later (Apple Silicon recommended; falls back cleanly on external displays without a physical notch).
- **Apple Command Line Tools** (`swift` 6.0+):
  ```bash
  xcode-select --install
  ```
- **Spotify.app** *(optional — required only for the Now Playing module)*.

### Build, Run & Package DMG
```bash
git clone git@github.com:g2panchitodev-ai/OpenNotch.git
cd OpenNotch

# Compile optimized release bundle (dist/OpenNotch.app) and launch
./scripts/run.sh

# Package a compressed release DMG + SHA-256 checksum (dist/OpenNotch-0.1.0-arm64.dmg)
./scripts/package-dmg.sh 0.1.0
```

### Other Build & Test Commands
```bash
# Fast debug iteration build
./scripts/run.sh --debug

# Build and sign dist/OpenNotch.app without launching (supports VERSION & NOTCH_SIGN_IDENTITY)
VERSION=0.1.0 ./scripts/bundle.sh --release

# Run all 17 unit & integration tests with Swift Testing (no Xcode needed)
./scripts/test.sh

# Regenerate Resources/AppIcon.icns from Resources/AppIcon-source.jpg
./scripts/generate-icon.swift Resources/AppIcon-source.jpg Resources/AppIcon.icns Resources/AppIcon-1024.png
```

### Automated GitHub Releases
Pushing a semantic version tag (`v*`) triggers [`.github/workflows/release.yml`](.github/workflows/release.yml) on a `macos-15` runner, which executes `./scripts/test.sh`, builds `OpenNotch-<version>-arm64.dmg` + `.sha256`, verifies the checksum, and publishes the GitHub Release automatically:
```bash
git tag v0.1.0
git push origin v0.1.0
```

---

## Controls & Gestures

| Action | Trigger |
| :--- | :--- |
| **Expand / Collapse** | Hover over the physical notch, click the notch, or press **`⌥⌘N`** globally |
| **Dismiss Panel** | Move pointer away, click anywhere outside the notch, or press **`Esc`** |
| **Switch Views** | **Two-finger horizontal swipe** on trackpad, click top-left icons, or **`⌘1`** (Music) · **`⌘2`** (System) · **`⌘3`** (Alerts) |
| **Play / Pause Spotify** | Click play/pause or press **`Space`** while on the Music view |
| **Scrub Track** | Click or drag anywhere along the progress bar |
| **Resting Mode & Permissions** | Click the monochrome notch icon in the macOS Menu Bar |

---

## Local Notification Channel API

OpenNotch exposes a zero-permission, user-scoped IPC channel via macOS `DistributedNotificationCenter` so scripts, CI hooks, timers, or local automations can push alerts straight into the notch.

### Channel Contract
- **Transport:** `DistributedNotificationCenter.default()`
- **Notification Name:** `dev.fcojrdzs.notch.notify`
- **Permissions Required:** None (local user session only; no TCP sockets opened)

### Payload Schema (`userInfo`)

| Field | Type | Required | Constraints & Sanitization |
| :--- | :--- | :---: | :--- |
| `title` | `String` | Conditional* | Max `80` chars (truncated with `…`); control chars & newlines collapsed to spaces |
| `body` | `String` | Conditional* | Max `180` chars (truncated with `…`); control chars & newlines collapsed to spaces |
| `app` | `String` | Optional | Max `32` chars; defaults to `"macOS"` if omitted or blank |

*\*At least one of `title` or `body` must be non-empty after whitespace/control-character sanitization; completely empty payloads are silently dropped.*

### Deduplication & Retention Policy
- **Deduplication:** Identical `(app, title, body)` fingerprints (case-insensitive) arriving within an **8-second sliding window** are suppressed.
- **Live Activity Display:** Triggers a `3.8 s` capsule toast when closed (never interrupts an already-expanded panel).
- **Inbox Retention:** Bounded in-memory FIFO capped at **15 most recent notifications**.

### Usage Examples

#### CLI Helper (`scripts/notch-notify.sh`)
```bash
./scripts/notch-notify.sh "Build Succeeded" "Release artifact compiled in 2.9s" "Terminal"
```

#### Shell / Build Pipeline Hook
```bash
swift test && ./scripts/notch-notify.sh "Tests Green" "All suites passed" "SwiftPM" \
  || ./scripts/notch-notify.sh "Tests Failed" "Check terminal output" "SwiftPM"
```

#### Swift (Direct IPC)
```swift
import Foundation

DistributedNotificationCenter.default().postNotificationName(
    Notification.Name("dev.fcojrdzs.notch.notify"),
    object: nil,
    userInfo: [
        "app": "Deploy",
        "title": "Production Updated",
        "body": "v0.1.0 is live with 0 errors"
    ],
    deliverImmediately: true
)
```

---

## `NotchCore` Public Swift API

The `NotchCore` library target is decoupled from `SwiftUI` and `NSWindow`, enabling standalone testing and reuse across macOS utilities.

### Deep-Module Seams (`Sources/NotchCore/Contracts/ServiceProtocols.swift`)

```swift
public protocol MediaProviding: Sendable {
    func stateStream() -> AsyncStream<SpotifyTrackState>
    func togglePlayPause() async
    func nextTrack() async
    func previousTrack() async
    func seek(to seconds: TimeInterval) async
    func permissionState() async -> PermissionState
    func refreshNow() async
}

public protocol SystemTelemetryProviding: Sendable {
    func metricsStream() -> AsyncStream<SystemMetricsSnapshot>
    func setSamplingMode(_ mode: TelemetrySamplingMode) async
}

public protocol NotificationCapturing: Sendable {
    func notificationStream() -> AsyncStream<NotchNotification>
    func accessibilityPermissionState() -> PermissionState
    func requestAccessibilityPrompt()
    func sendTestNotification()
}
```

### Pure State Machine (`Sources/NotchCore/State/NotchStateMachine.swift`)

All UI mode transitions are computed deterministically without side effects:

```swift
let initial = NotchMachineState(mode: .dormant, activeTab: .nowPlaying, idleBehavior: .alcoveExact)
let (nextState, effects) = NotchStateMachine.reduce(state: initial, event: .hoverEntered)
// nextState.mode == .expanded(.nowPlaying)
// effects == []
```

---

## Architecture

```mermaid
flowchart LR
    subgraph OS["macOS 15 Sources"]
        SP["Spotify (DistributedNotification + osascript)"]
        MACH["Darwin/Mach + IOKit + getifaddrs"]
        AX["NotificationCenter (AXUIElement)"]
        CLI["Local IPC (dev.fcojrdzs.notch.notify)"]
    end

    subgraph Core["NotchCore (Library Target)"]
        MS["SpotifyService"]
        SM["SystemMonitorService"]
        NS["NotificationCaptureService"]
        FSM["NotchStateMachine"]
        STORE["NotchStore (@MainActor @Observable)"]
    end

    subgraph App["NotchApp (Executable Target)"]
        GEO["NotchGeometry (NSScreen)"]
        PANEL["NotchPanelController (Fixed NSPanel)"]
        MON["GlobalInteractionMonitor (Hover + Swipe + ⌥⌘N)"]
        UI["SwiftUI Obsidian Design System"]
    end

    SP --> MS
    MACH --> SM
    AX --> NS
    CLI --> NS

    MS -->|AsyncStream| STORE
    SM -->|AsyncStream| STORE
    NS -->|AsyncStream| STORE
    FSM <--> STORE

    GEO --> PANEL
    MON --> STORE
    STORE --> UI
    UI --> PANEL
```

### Project Layout
```text
OpenNotch/
├── .github/workflows/
│   └── release.yml               # Automated macOS 15 test + DMG + GitHub Release CI
├── Package.swift
├── CHANGELOG.md
├── LICENSE
├── public/
│   ├── logo-on.png               # Brand emblem master
│   └── hero-light.png            # Minimalist light README hero banner
├── Resources/
│   ├── AppIcon-source.jpg        # Master icon artwork
│   ├── AppIcon-1024.png          # Rendered macOS squircle preview
│   └── AppIcon.icns              # Compiled 10-density Retina icon
├── Sources/
│   ├── NotchCore/                # Models, Protocols, Pure FSM, Native Services
│   └── NotchApp/                 # Window Host, Design System, SwiftUI Views
├── Tests/
│   └── NotchCoreTests/           # 17 Swift Testing unit & seam integration tests
└── scripts/
    ├── bundle.sh                 # SwiftPM build + Info.plist + icon + codesign
    ├── package-dmg.sh            # Native macOS UDZO DMG + SHA-256 packager
    ├── run.sh                    # Rebuild and relaunch dist/OpenNotch.app
    ├── test.sh                   # Command Line Tools Swift Testing runner
    ├── generate-icon.swift       # Reproducible Apple HIG squircle icon builder
    ├── generate-readme-hero.swift # Minimalist README banner generator
    └── notch-notify.sh           # Local IPC notification CLI
```

---

## Permissions, Error Handling & Troubleshooting

OpenNotch runs locally without App Sandbox and degrades cleanly if optional permissions are declined:

| Permission | Scope | Behavior When Denied / Error Handling |
| :--- | :--- | :--- |
| **Automation → Spotify** | Fetch album art URL & send playback commands | `SpotifyService` detects AppleEvent `-1743`, opens a circuit breaker after 3 consecutive failures (0 background retries), and displays a one-click **Reintentar** prompt. Never auto-launches Spotify when closed. |
| **Accessibility** | Read banners from `com.apple.notificationcenterui` | `NotificationCaptureService` checks `AXIsProcessTrusted()` before querying `AXUIElement`. When denied, the local IPC channel (`notch-notify.sh`) remains active and the Alerts tab offers an **Activar** button. |

### Common Troubleshooting
- **macOS asks for Accessibility again after rebuilding:** Ad-hoc signing (`codesign -s -`) changes the binary's CDHash on every rebuild. To preserve TCC permissions across rebuilds, create a local self-signed code-signing certificate in Keychain Access and pass it via environment variable:
  ```bash
  NOTCH_SIGN_IDENTITY="My Local Dev Cert" ./scripts/run.sh
  ```
- **Running `swift test` directly fails with `no such module 'Testing'`:** On machines with Command Line Tools and no full Xcode installation, use `./scripts/test.sh`, which points SwiftPM directly to CLT's `Testing.framework` and disables the broken `_Testing_Foundation` cross-import overlay.
- **Spotify playback controls unresponsive:** Verify **System Settings → Privacy & Security → Automation → Notch → Spotify** is enabled, then click **Spotify: Conectar ahora** in the Menu Bar icon.

---

## License

This project is licensed under the **[PolyForm Noncommercial License 1.0.0](LICENSE)** (`PolyForm-Noncommercial-1.0.0`).

- **Allowed:** Cloning, building, modifying, and running OpenNotch locally for personal, educational, research, or noncommercial use.
- **Not Allowed:** Selling, redistributing in paid app stores/bundles, or any commercial monetization by third parties without explicit written permission from the copyright holder.

Copyright © 2026 **Francisco J. Rodriguez S.**
