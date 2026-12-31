<div align="center">
  <img src="assets/branding/vyra_icon.png" alt="VYRA" width="96" />

  <h1>VYRA</h1>

  <p>Offline-first Android music player crafted with an authentic Apple iOS-inspired design language.</p>

  <p>
    <a href="https://github.com/IconicAashu/VYRA/releases/tag/v5.1.0">
      <img src="https://img.shields.io/badge/version-v5.1.0-09090B?style=flat-square" alt="Version v5.1.0" />
    </a>
    <img src="https://img.shields.io/badge/platform-Android-09090B?style=flat-square" alt="Platform Android" />
    <img src="https://img.shields.io/badge/framework-Flutter-09090B?style=flat-square" alt="Framework Flutter" />
    <a href="https://github.com/IconicAashu/VYRA">
      <img src="https://img.shields.io/badge/repo-GitHub-111114?style=flat-square" alt="GitHub Repository" />
    </a>
    <a href="LICENSE">
      <img src="https://img.shields.io/badge/license-All_Rights_Reserved-FF3B30?style=flat-square" alt="License All Rights Reserved" />
    </a>
  </p>

  <p>
    <a href="#screenshots">Screenshots</a> ·
    <a href="#features">Features</a> ·
    <a href="#download--installation">Download</a> ·
    <a href="#whats-new-in-v510">What's New</a> ·
    <a href="#privacy--network-usage">Privacy</a> ·
    <a href="#developer--links">Developer</a> ·
    <a href="#license">License</a>
  </p>
</div>

---

## Overview

**VYRA** is an offline-first Android music player designed around calm Apple iOS aesthetics, smooth physics, and fast local playback. Every screen pairs crisp Light (`#F2F2F7`) and true AMOLED Dark (`#000000`) modes with zero ads, zero analytics, and zero background tracking.

---

## Screenshots

<div align="center">
  <table>
    <tr>
      <td align="center"><img src="Screenshot/home.jpg" alt="Home" width="180" /><br /><sub><b>Home</b><br />PULSE &amp; Quick Songs</sub></td>
      <td align="center"><img src="Screenshot/songs.jpg" alt="Songs" width="180" /><br /><sub><b>Songs</b><br />Songs Library</sub></td>
      <td align="center"><img src="Screenshot/library.jpg" alt="Library" width="180" /><br /><sub><b>Library</b><br />Library &amp; Playlists</sub></td>
      <td align="center"><img src="Screenshot/immersive-player.jpg" alt="Immersive Player" width="180" /><br /><sub><b>Immersive Player</b><br />Full-Bleed Artwork</sub></td>
      <td align="center"><img src="Screenshot/classic-player.jpg" alt="Classic Player" width="180" /><br /><sub><b>Classic Player</b><br />Wave Progress Bar</sub></td>
    </tr>
  </table>
</div>

---

## Features

### Dual Player Experiences
- **Classic Player:** Adaptive full-screen artwork gradient, floating rounded cover art, enlarged symmetric dual-side sound wave progress bar (always on), horizontal Equalizer icon with crisp `1px` vertical capsule pill dividers (in both normal and Lyrics views, with `⋮` hidden during Lyrics), codec/format pill, and matching `Audio Output` button.
- **Immersive Player:** Dedicated Dark Mode full-bleed artwork dissolve with smooth drag and swipe transitions (zero hard horizontal cutout), proportional un-zoomed artwork framing, rich artwork-color gradient bleed, adaptive status bar contrast, drag grabber pill, real system volume slider, and a compact symmetric sound wave scrubber toggleable under **Settings → Player**.

### Synced Lyrics & Search Lyrics
- Smooth time-synced lyrics with romanization (`ABC`) and translation (`文A`) toggles.
- 4-second auto-hide playback controls that reveal on tap or user scroll while playback auto-scroll stays undisturbed.
- Choreographed `[ABC | 文A | Q]` pill glide with a top-left frosted circular down-chevron in Immersive Lyrics.
- Dark transparent in-sheet `Search Lyrics` card with instant live filtering.

### Authentic Apple iOS Interface & Navigation
- Cohesive Light (`#F2F2F7`) and true AMOLED Dark (`#000000`) parity across `Home`, `Songs`, `Library`, `Search`, `History`, `Albums`, `Artists`, `Settings`, `About VYRA`, and `About Developer`.
- Icon-only floating 4-tab capsule dock (`Home`, `Songs`, `Library`, `Search`) with restored custom VYRA icons, sliding active oval pill, spring scrubbing physics, and Apple-red active accent.
- Single-line frosted capsule `Mini-Player` with inline flush-left `Title · Artist`, circular progress ring around Play/Pause, Skip Next, and tap/swipe gestures.
- Unified instant frosted glass `⋯` action and context menus app-wide with whole-sheet drag-to-dismiss.
- Consistent bold-title and muted-artist typography hierarchy, `0.5px` hairline dividers, and iOS Inset Grouped `Settings`.

### Audio Output Switcher
- Minimal Apple AirPlay-style frosted sheet accessible from both **Classic** and **Immersive** players.
- Lists real connected Android audio output routes (phone speaker, wired/USB, Bluetooth/BLE) with deduplication, active route highlight, and quick access to System Output and Bluetooth settings.

### PULSE & Soundprint 2026
- Twilight comet sky `PULSE` listening card on `Home` with live daily listening goal progress, animated streak badge, 7-day connected dot-and-line timeline, and real `plays · total` summary.
- `Soundprint 2026` listening recap experience with saveable editorial summary cards.

### Dynamic Artwork Glass Home-Screen App Widgets
Three coordinated, resizable Android widgets with automatic Light and AMOLED Dark parity, real per-song artwork tinting, and responsive controls:
- **`VYRA Now Playing` (`2×2`):** Square cover card with live indicator, title/artist, circular Play/Pause control, and hairline progress bar.
- **`VYRA Mini Bar` (`4×1`):** Slim frosted capsule echoing the in-app Mini-Player with responsive Previous, Play/Pause, and Skip Next controls.
- **`VYRA Player & Shelf` (`4×2`):** Flagship card featuring artwork-tinted glass, Favorite heart toggle, listening streak badge, elapsed/remaining timestamps, transport cluster, and quick-launch recent song tiles.

### Upgraded Media Notification
- Current monochrome beamed VYRA notification emblem (`drawable/ic_vyra_notif`).
- Real per-song embedded album artwork with dynamic Android SystemUI color blending (strictly cleared when a track has no embedded cover).
- Full 5-slot controls (`Shuffle`, `Previous`, `Play/Pause`, `Next`, `Repeat`) including Android 13–16 side controls.

### Library Management, Artwork & Customization
- **`Library`:** Curated `2×2` visual bento cards (`Albums`, `Artists`, `Favorites`, `History`) and streamlined Playlists with a single `+ New` header action.
- **`Albums` & `Artists`:** Clean 3-column locked grids with bold rounded sort/filter controls and custom **Add/Change Photo** sheets offering both **Search online** (web image search) and **From gallery** (stored separately from per-song embedded covers).
- **Per-Song Artwork Isolation:** Direct embedded cover extraction per audio file so unrelated songs never share or bleed stale artwork.
- **History & Audio Tools:** Duplicate-debounced `History` matching the `Songs` list layout, Equalizer with native spatial audio bridge, song tag and genre editing, and `Backup & Restore v2` JSON export/import.

### Live GitHub Update Checker
- Built directly into **Settings → About VYRA**, targeting `https://github.com/IconicAashu/VYRA/releases/latest` with proper version comparison, graceful offline/rate-limit handling, and smart `arm64-v8a` / Universal APK selection.

---

## Download & Installation

Get the latest official release from [GitHub Releases](https://github.com/IconicAashu/VYRA/releases/latest). Requires **Android 8.0 (API 26) or newer** (targets Android API 35).

| File | Target | Notes |
| --- | --- | --- |
| **`VYRA-v5.1.0-arm64.apk`** | `arm64-v8a` | Smaller download, recommended for most modern 64-bit Android phones |
| **`VYRA-v5.1.0.apk`** | Universal (`arm64-v8a`, `armeabi-v7a`, `x86_64`) | Works on 64-bit, 32-bit, and x86_64 Android devices |

### How to Install
1. Download **`VYRA-v5.1.0-arm64.apk`** (or **`VYRA-v5.1.0.apk`** for universal compatibility) from the [latest release](https://github.com/IconicAashu/VYRA/releases/latest).
2. Open the downloaded file on your Android device. If prompted, allow **Install unknown apps** for your browser or file manager.
3. Tap **Install**, then open **VYRA**. Existing official VYRA installs can update directly over the previous version.

> **Data note:** Uninstalling clears all local app data (`allowBackup="false"`, cloud backup and device transfer disabled). Export a backup from **Settings → Backup and restore** before uninstalling or switching devices.

### Checksums (SHA-256)

| File | Size | SHA-256 |
| --- | --- | --- |
| `VYRA-v5.1.0-arm64.apk` | `24.65 MB` (`25844126` bytes) | `FEC6E2D0EA2B1A723477E8A7DAA5D5BB6E5CEBE2A0840160A4566EE70768B6C6` |
| `VYRA-v5.1.0.apk` | `62.86 MB` (`65909908` bytes) | `03E680FCDF8E67C48A6401FCCEA40021896403C4596A00D54ACA89462D3679CA` |
| `VYRA-v5.1.0-source.zip` | `5.44 MB` (`5705841` bytes) | `A58112557271E01A61BD8D1469B7E9C4011C24082D3D010C1587E323884CFFA2` |

<<<<<<< HEAD
---

## What's New in `v5.1.0`

- Cohesive Apple iOS-inspired redesign across `Home`, `Songs`, `Library`, `Search`, `History`, `Albums`, `Artists`, `Settings`, `About VYRA`, and `About Developer` (Light & true AMOLED Dark parity).
- Twilight comet sky `PULSE` card with daily goal bar, animated streak badge, and 7-day connected dot-and-line timeline.
- Streamlined icon-only 4-tab floating capsule dock with restored custom VYRA icons and single-line frosted `Mini-Player`.
- Single `+ New` playlist action on `Library` and clean direct-to-grid `Albums` and `Artists` layouts (top spotlight hero cards removed).
- Unified **Add/Change Photo** sheet with **Search online** and **From gallery** options for custom Artist portraits and Album covers.
- Dual wave-enabled players: enlarged symmetric wave on `Classic Player` with `1px` pill dividers, and toggleable compact symmetric wave on `Immersive Player` (`Settings → Player`).
- 4-second auto-hide Lyrics choreography with fixed dark frosted `Search Lyrics` card.
- Instant frame-1 frosted blur and whole-sheet drag-to-dismiss on `Audio Output` and all `⋯` context menus.
- Upgraded Media Notification with current VYRA logo, embedded album art color blend, and 5-slot `Shuffle` / `Repeat` controls.
- Three new Dynamic Artwork Glass home-screen widgets (`2×2`, `4×1`, `4×2`).
- Hardened live GitHub update checker targeting `IconicAashu/VYRA`.
=======
```

Without these values, Gradle falls back to the debug signing config.
>>>>>>> 905bee00a4968e9996122f1729859749f91df84e

---

## Privacy & Network Usage

VYRA is local-first: your audio files, playlists, favorites, listening history, stats, and backups stay entirely on your device. There are **no ads**, **no analytics**, and **no background tracking**.

Network access is used **strictly on demand** when you explicitly trigger:
- **Lyrics search** (fetching synchronized lyrics or online lookup).
- **Artist / Album web photo search** (`Search online` inside Add/Change Photo).
- **Update check** (`Settings → About VYRA → Software Update` querying public GitHub Releases).

---

## Tech Stack Overview

- **Flutter & Dart:** Cross-component UI, state management, smooth spring animations, and responsive layouts.
- **Kotlin (Android Native):** Audio engine, spatial audio DSP bridge, real Android Audio Output route detection, `MediaSession` / `MediaStyle` notifications, and Dynamic Artwork Glass `AppWidget` rendering and sync.
- **Local Storage:** On-device SQLite and preferences for offline library indexing, listening history, playlists, stats, settings, and `Backup & Restore v2`.

---

## Developer & Links

**Aashu Kumar** ([`@IconicAashu`](https://github.com/IconicAashu))

- **GitHub Profile:** [github.com/IconicAashu](https://github.com/IconicAashu)
- **Repository:** [github.com/IconicAashu/VYRA](https://github.com/IconicAashu/VYRA)
- **Releases:** [github.com/IconicAashu/VYRA/releases](https://github.com/IconicAashu/VYRA/releases)
- **Telegram:** [t.me/VCDevlopement](https://t.me/VCDevlopement)
- **Email:** `aashu@hilmail.co`

---

## License

**VYRA — Proprietary License (All Rights Reserved)**

Copyright (c) 2026 Aashu Kumar (IconicAashu). All rights reserved.

Source code is publicly viewable strictly for learning and personal verification, and official releases may be installed for personal, non-commercial use. Redistribution, sublicensing, commercial use, or publishing modified/rebranded forks without prior written permission is prohibited.

See the [LICENSE](LICENSE) file (published at [github.com/IconicAashu/VYRA/blob/main/LICENSE](https://github.com/IconicAashu/VYRA/blob/main/LICENSE)) for full terms.
