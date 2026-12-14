<p align="center">
  <img src="public/hero-light.png" width="100%" alt="OpenNotch — Native macOS Dynamic Island for MacBook" />
</p>

<p align="center">
  <a href="https://github.com/g2panchitodev-ai/OpenNotch/releases/download/v0.1.0/OpenNotch-0.1.0-arm64.dmg">
    <img src="public/download-button-light.svg" width="276" height="52" alt="Download OpenNotch for macOS (.dmg)" />
  </a>
  <br />
  <sub>macOS 15+ · Apple Silicon · v0.1.0 · <a href="https://github.com/g2panchitodev-ai/OpenNotch/releases/download/v0.1.0/OpenNotch-0.1.0-arm64.dmg.sha256">SHA-256</a> · <a href="https://github.com/g2panchitodev-ai/OpenNotch/releases">All Releases</a></sub>
</p>

<p align="center">
  <a href="#preview">Preview</a>
  &nbsp;·&nbsp;
  <a href="#install">Install</a>
  &nbsp;·&nbsp;
  <a href="#build-from-source">Build</a>
  &nbsp;·&nbsp;
  <a href="#controls">Controls</a>
  &nbsp;·&nbsp;
  <a href="#notification-api">Notification API</a>
  &nbsp;·&nbsp;
  <a href="#architecture">Architecture</a>
  &nbsp;·&nbsp;
  <a href="#security--privacy">Security</a>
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

**OpenNotch** is a native macOS utility built with **Swift 6, SwiftUI, AppKit, Darwin/Mach, IOKit, and CoreAnimation** that transforms the MacBook camera notch into a minimalist Dynamic Island — with zero third-party dependencies and no Xcode required.

- **Exact Hardware Fit:** Reads `NSScreen.safeAreaInsets` and auxiliary top areas to match the MacBook's physical notch dimensions and stay flush when idle.
- **Spotify Now Playing:** Event-driven playback state (`DistributedNotificationCenter`), artwork caching with `128×128 px` ImageIO downsampling, centered transport controls, interactive scrubbing, 5-bar CoreAnimation GPU waveform, and an artwork-only track-change pulse when closed.
- **Apple Silicon Telemetry:** Native CPU deltas (`host_processor_info`), Activity Monitor–aligned Memory (`host_statistics64`), Network TX/RX (`getifaddrs`), Battery (`IOKit.ps`), Thermal state, and a 60-second Metal-backed sparkline.
- **Unified Notifications:** Captures macOS Notification Center banners via `AXUIElement` (optional Accessibility permission) plus a zero-permission local IPC channel (`dev.opennotch.notify`).
- **Low Resource Footprint:** `~1.3 MB` release bundle, `~18–19 MB` physical memory footprint, `0.0%` steady-state idle CPU.

---

## Preview

<p align="center">
  <a href="public/img1.png">
    <img src="public/preview-ambient.png" width="88%" alt="OpenNotch ambient mode merged with the MacBook notch" />
  </a>
  <br />
  <sub><strong>Ambient</strong> — sits flush at the exact MacBook notch height with album artwork and live GPU waveform.</sub>
</p>

<br />

<p align="center">
  <a href="public/img3.png">
    <img src="public/preview-expanded-v2.png" width="88%" alt="OpenNotch expanded Dynamic Island with Spotify, battery, and telemetry" />
  </a>
  <br />
  <sub><strong>Expanded</strong> — hover or press <code>⌥⌘N</code> for centered Spotify controls, micro-battery, Apple Silicon telemetry, and alerts.</sub>
</p>

---

## Install

Requires **macOS 15.0 (Sequoia)** or later on Apple Silicon.

1. Download **[OpenNotch-0.1.0-arm64.dmg](https://github.com/g2panchitodev-ai/OpenNotch/releases/download/v0.1.0/OpenNotch-0.1.0-arm64.dmg)** directly *(or browse [all releases](https://github.com/g2panchitodev-ai/OpenNotch/releases))*.
2. Open the `.dmg` and drag **OpenNotch** into **Applications**.
3. Launch **OpenNotch** from Applications or Spotlight. *(Optional: enable **Launch at Login** from the Menu Bar icon).*

**First launch (unsigned build):** macOS Gatekeeper may display a one-time warning. Go to **System Settings → Privacy & Security → Open Anyway**, then confirm **Open**.

```bash
# Optional SHA-256 verification
shasum -a 256 -c OpenNotch-0.1.0-arm64.dmg.sha256
```

---

## Build from Source

### Requirements
- **macOS 15.0+**
- **Apple Command Line Tools** (`xcode-select --install`, Swift 6.0+)
- **Spotify.app** *(optional, for the Now Playing view)*

### Commands
```bash
git clone https://github.com/g2panchitodev-ai/OpenNotch.git
cd OpenNotch

# Build release bundle (dist/OpenNotch.app) and launch
./scripts/run.sh

# Run Swift Testing suite (no Xcode required)
./scripts/test.sh

# Package compressed DMG + SHA-256 checksum into dist/
./scripts/package-dmg.sh
```

---

## Controls

| Action | Trigger |
| :--- | :--- |
| **Expand / Collapse** | Hover over the notch, click the notch, or press **`⌥⌘N`** |
| **Dismiss** | Move pointer away, click outside the notch, or press **`Esc`** |
| **Switch Views** | **Two-finger horizontal swipe** on trackpad, top-left icons, or **`⌘1`** / **`⌘2`** / **`⌘3`** |
| **Play / Pause** | Click transport controls or press **`Space`** in the Music view |
| **Seek Track** | Click or drag on the progress bar |
| **Settings & Permissions** | Menu Bar monochrome notch icon |

---

## Notification API

OpenNotch exposes a local, user-scoped IPC channel via `DistributedNotificationCenter` requiring no permissions or open network ports.

- **Channel Name:** `dev.opennotch.notify`
- **Deduplication:** Identical `(app, title, body)` entries are suppressed within an `8 s` sliding window.
- **Retention:** Bounded in-memory inbox of the `15` most recent notifications; triggers a `3.8 s` Live Activity toast when closed.

### Payload Schema (`userInfo`)

| Key | Type | Required | Constraints |
| :--- | :--- | :---: | :--- |
| `title` | `String` | Conditional* | Max `80` chars; control characters and newlines collapsed |
| `body` | `String` | Conditional* | Max `180` chars; control characters and newlines collapsed |
| `app` | `String` | Optional | Max `32` chars; defaults to `"macOS"` |

*\*At least one of `title` or `body` must be non-empty after sanitization; empty payloads are ignored.*

### Examples

```bash
# CLI helper
./scripts/notch-notify.sh "Build Succeeded" "All checks passed" "Terminal"
```

```swift
// Direct Swift IPC
import Foundation

DistributedNotificationCenter.default().postNotificationName(
    Notification.Name("dev.opennotch.notify"),
    object: nil,
    userInfo: [
        "app": "CI",
        "title": "Tests Passed",
        "body": "All suites green"
    ],
    deliverImmediately: true
)
```

---

## Architecture

The codebase separates platform-agnostic state and services (`NotchCore`) from the AppKit/SwiftUI window host (`NotchApp`):

```mermaid
flowchart LR
    subgraph OS["macOS 15 Sources"]
        SP["Spotify (Events + osascript)"]
        MACH["Darwin/Mach + IOKit + getifaddrs"]
        AX["NotificationCenter (AXUIElement)"]
        IPC["Local IPC (dev.opennotch.notify)"]
    end

    subgraph Core["NotchCore"]
        MS["SpotifyService"]
        SM["SystemMonitorService"]
        NS["NotificationCaptureService"]
        FSM["NotchStateMachine"]
        STORE["NotchStore (@MainActor @Observable)"]
    end

    subgraph App["NotchApp"]
        GEO["NotchGeometry"]
        PANEL["NotchPanelController (Fixed NSPanel)"]
        MON["GlobalInteractionMonitor"]
        UI["SwiftUI Design System"]
    end

    SP --> MS
    MACH --> SM
    AX --> NS
    IPC --> NS
    MS & SM & NS -->|AsyncStream| STORE
    FSM <--> STORE
    GEO --> PANEL
    MON --> STORE
    STORE --> UI --> PANEL
```

### `NotchCore` Module Seams (`Sources/NotchCore/Contracts/ServiceProtocols.swift`)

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

### Project Layout
```text
OpenNotch/
├── Package.swift
├── Sources/
│   ├── NotchCore/       # Models, protocols, pure state machine, native OS services
│   └── NotchApp/        # Window host, hardware geometry, design system, SwiftUI views
├── Tests/
│   └── NotchCoreTests/  # Swift Testing unit and seam integration suites
├── Resources/           # App icon source and compiled .icns
└── scripts/             # Build, test, DMG packaging, and CLI notification scripts
```

---

## Security & Privacy

### What Installing OpenNotch Involves
1. **Unsigned User-Space App (No Root Access):** OpenNotch runs strictly inside your standard user session — it never asks for `sudo`, installs no privileged system daemons, and opens no network ports. Because releases are distributed outside the Mac App Store without a paid Apple notarization certificate, macOS Gatekeeper requests a one-time manual approval on first launch; every DMG includes a `SHA-256` checksum for verification.
2. **Two Optional macOS Permissions (TCC):** *Automation → Spotify* is used solely for playback metadata/controls, and *Accessibility* is optional to mirror Notification Center banners (`com.apple.notificationcenterui` only — it never inspects other app windows or injects keyboard/mouse input). Declining either keeps the remaining modules fully functional.
3. **Local-First & Zero Persistence:** All source code is auditable with **0 third-party dependencies**. No data is written to disk (`UserDefaults`, SQLite, Keychain, and filesystem storage are unused); track state, telemetry history (60 samples), and recent alerts (max 15) live strictly in temporary RAM and clear on quit.

### Security FAQ

| Question | Answer |
| :--- | :--- |
| **Does OpenNotch connect to any server?** | **No backend or proprietary server.** The sole outbound network call in the entire codebase is fetching Spotify album artwork over strict `HTTPS` from allowlisted Spotify CDNs (`scdn.co`, `spotifycdn.com`) using an ephemeral `URLSession` (no cookies, no disk cache, `5 MB` cap). When Spotify is idle, **0 network requests** occur. |
| **Does it send telemetry, analytics, or crash reports?** | **No.** Zero external metrics, zero tracking, zero analytics. Hardware telemetry stays strictly in memory. |
| **Does it collect or store personal data?** | **No.** Nothing is persisted to disk or transmitted externally. |
| **Which local macOS services does it access?** | Only local OS APIs within your user session: **Spotify** (`DistributedNotificationCenter` + out-of-process `osascript` with `1.5 s` timeout), **Darwin/Mach & IOKit** (CPU, RAM, byte counters on `en*`, battery, thermal), **NotificationCenter** (`AXUIElement`, optional), **Local IPC** (`dev.opennotch.notify`), **AppKit/Carbon** (hover & `⌥⌘N` hotkey; no global keylogging), and **ServiceManagement** (`SMAppService.mainApp`, optional Launch at Login). |

### Permissions & Troubleshooting

| Permission | Purpose | Fallback When Denied |
| :--- | :--- | :--- |
| **Automation → Spotify** | Fetch artwork URL & playback commands | Circuit breaker opens after 3 AppleEvent `-1743` errors; never auto-launches Spotify |
| **Accessibility** | Capture macOS Notification Center banners | Local IPC channel (`dev.opennotch.notify`) remains fully operational |

- **Accessibility prompts again after rebuilding:** Ad-hoc signing (`codesign -s -`) changes the binary hash on rebuild. Pass a persistent local signing identity to preserve permissions:
  ```bash
  NOTCH_SIGN_IDENTITY="Your Local Dev Certificate" ./scripts/run.sh
  ```
- **`swift test` fails without full Xcode:** Use `./scripts/test.sh`, which configures Command Line Tools' `Testing.framework` automatically.

---

## License

Licensed under the **[PolyForm Noncommercial License 1.0.0](LICENSE)** (`PolyForm-Noncommercial-1.0.0`).

- **Permitted:** Personal, local, educational, research, and noncommercial use and modification.
- **Prohibited:** Commercial use, resale, paid distribution, or monetization without explicit written permission from the copyright holder.
