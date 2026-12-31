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
  </p>
</div>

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

- **Dual Player Experiences**
  - **Classic Player:** Floating cover artwork gradient, enlarged symmetric dual-side sound wave progress bar, horizontal Equalizer capsule pill with crisp `1px` vertical dividers, and direct Audio Output switcher.
  - **Immersive Player:** Dark Mode full-bleed artwork dissolve with rich dynamic color bleed, proportional framing, adaptive status bar contrast, real system volume slider, and a toggleable compact symmetric wave progress bar (`Settings -> Player`).
- **Synced Lyrics:** Live synchronized lyrics with 4-second auto-hide controls, smooth `[ABC | 文A | Q]` pill glide choreography, romanization and translation toggles, and an in-sheet dark frosted Lyrics Search card.
- **Refined iOS-Inspired Interface:** Cohesive Light (`#F2F2F7`) and true AMOLED Dark (`#000000`) parity across `Home`, `Songs`, `Library`, `Search`, `History`, `Albums`, `Artists`, `Settings`, `About VYRA`, and `About Developer`. Includes an icon-only floating 4-tab capsule dock, single-line frosted Mini-Player, `0.5px` hairline dividers, and frame-1 frosted glass menus and sheets with whole-sheet swipe-to-dismiss.
- **Connected Audio Output Switcher:** Clean AirPlay-style bottom sheet listing real connected Android audio output routes (`Bluetooth`, `Wired`, `This phone`) with quick access to the OS media switcher and Bluetooth settings.
- **PULSE & Soundprint 2026:** Twilight comet sky listening tracker with daily goal progress, animated streak badge, 7-day connected dot-and-line timeline, real play counts, and exportable `Soundprint 2026` recap cards.
- **Dynamic Artwork Glass Home-Screen Widgets:** Three coordinated, resizable Android widgets with automatic Light and AMOLED Dark parity:
  - `VYRA Now Playing` (`2x2`)
  - `VYRA Mini Bar` (`4x1`)
  - `VYRA Player & Shelf` (`4x2` with Favorite toggle, listening streak, transport controls, and quick-launch recent tracks)
- **Upgraded Media Notification:** Current beamed VYRA emblem (`drawable/ic_vyra_notif`), real per-song embedded album artwork with dynamic Android SystemUI color blending, and 5-action / Android 13–16 `CustomAction` controls (`Shuffle`, `Previous`, `Play/Pause`, `Next`, `Repeat`).
- **Library & Customization:** On-demand web image search (`Search online`) and device gallery picker (`From gallery`) for custom Artist portraits and Album covers (stored separately from per-song embedded artwork in `artwork_cache_v2`), duplicate-debounced History, tag and genre editing, 9-band Equalizer with spatial audio DSP bridge, and native `Backup & Restore v2` JSON export/import.
- **Privacy & Offline-First:** Zero ads, zero analytics, and zero background tracking. Local playback works completely offline; network calls run strictly on demand when you trigger Lyrics search, online Artist/Album photo search, or GitHub update checks.

---

## Download & Installation

Download the latest signed Android APK from [GitHub Releases](https://github.com/IconicAashu/VYRA/releases/latest):

| File | Target | Notes |
| --- | --- | --- |
| **`VYRA-v5.1.0.apk`** | Universal (`arm64-v8a`, `armeabi-v7a`, `x86_64`) | Recommended for all Android devices (Android 8.0+) |

> **Data note:** Uninstalling clears all local app data (`allowBackup="false"`, cloud backup and device transfer disabled). Export a backup from **Settings -> Backup and restore** before uninstalling or switching devices.

---

## Build From Source

```bash
git clone https://github.com/IconicAashu/VYRA.git
cd VYRA
flutter pub get
flutter test

# Universal release APK (all ABIs)
flutter build apk --release
```

### Release Signing

To sign your own release build, create or update `android/local.properties` (or pass environment variables) with your own keystore values. Never commit keystores or passwords:

```properties
VYRA_KEYSTORE_PATH=/path/to/your-release.jks
VYRA_KEYSTORE_PASSWORD=your_store_password
VYRA_KEY_ALIAS=your_key_alias
VYRA_KEY_PASSWORD=your_key_password
```

Without these properties, Gradle falls back to the debug signing config.

---

## Tech Stack

- **UI & State:** Flutter, Dart, Riverpod, SQLite (`sqflite`), `shared_preferences`
- **Audio & Android Integration:** Kotlin native bridge (`MediaMetadataRetriever`, Scoped Storage pickers, AudioFX DSP), `just_audio`, `audio_service`, `audio_session`, Android `MediaSessionCompat` & `AppWidgetProvider`

---

## Developer & Links

Built by **Aashu Kumar** ([`@IconicAashu`](https://github.com/IconicAashu))

- Repository: [github.com/IconicAashu/VYRA](https://github.com/IconicAashu/VYRA)
- Releases: [github.com/IconicAashu/VYRA/releases](https://github.com/IconicAashu/VYRA/releases)
- Telegram: [t.me/VCDevlopement](https://t.me/VCDevlopement)
- Email: `aashu@hilmail.co`

---

## License

No separate `LICENSE` file is currently included in this repository. All rights reserved by the author unless otherwise specified.
