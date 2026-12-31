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

## Key Features (v5.1.0)

- **Dual Players:**
  - **Classic Player:** Adaptive cover artwork gradient, symmetric dual-side wave scrubber, horizontal EQ pill with `1px` vertical dividers, and direct Audio Output switcher.
  - **Immersive Player:** Dark Mode full-bleed dissolve with rich artwork-color bleed, toggleable compact symmetric wave (`Settings -> Player`), real system volume slider, and adaptive status bar contrast.
- **Synced Lyrics:** 4-second auto-hide choreography, animated `[ABC | 文A | Q]` pill glide, romanization and translation toggles, and dark transparent `Search Lyrics` card.
- **Authentic iOS Inset Grouped UI:** Light (`#F2F2F7`) and true AMOLED Dark (`#000000`) parity across `Home`, `Songs`, `Library`, `Search`, `History`, `Albums`, `Artists`, `Settings`, `About VYRA`, and `About Developer`. Includes an icon-only floating 4-tab capsule dock, single-line frosted Mini-Player, and frame-1 frosted glass sheets and menus with whole-card drag-to-dismiss.
- **Audio Output Switcher:** Real connected Android audio route detection (`Bluetooth`, `Wired`, `This phone`) with quick access to System Output and Bluetooth settings from both players.
- **PULSE & Soundprint 2026:** Twilight comet sky listening card, daily listening goal, connected 7-day streak timeline, real play counts, and saveable `Soundprint 2026` recap cards.
- **3 Home-Screen App Widgets:** Resizable **Dynamic Artwork Glass** widgets with Light and AMOLED Dark parity: `VYRA Now Playing` (`2x2`), `VYRA Mini Bar` (`4x1`), and `VYRA Player & Shelf` (`4x2`).
- **Media Notification:** Current beamed VYRA logo (`drawable/ic_vyra_notif`), embedded album art with dynamic Android SystemUI color blending, and 5-slot / Android 13+ `Shuffle` and `Repeat` controls.
- **Library Tools:** Online web image search and gallery picker for custom Artist and Album photos (isolated from per-song embedded covers in `artwork_cache_v2`), duplicate-safe History, tag and genre editing, `Backup & Restore v2`, Equalizer, and native spatial audio bridge.
- **Live GitHub Update Checker:** Targets `https://github.com/IconicAashu/VYRA/releases/latest`, auto-picking the `arm64-v8a` or Universal APK with clean SemVer, draft/prerelease, rate-limit, and offline handling.
- **Privacy & Offline-First:** Local-first playback with zero ads and zero tracking. Network calls run strictly on demand (Lyrics search, user-triggered Artist/Album photo search, and GitHub update check).

---

## Download & Install

Download signed release APKs from [GitHub Releases](https://github.com/IconicAashu/VYRA/releases/latest):

| File | Target | Notes |
| --- | --- | --- |
| **`VYRA-v5.1.0-arm64.apk`** | `arm64-v8a` | Smaller build, recommended for most modern 64-bit Android phones |
| **`VYRA-v5.1.0.apk`** | Universal (`arm64-v8a`, `armeabi-v7a`, `x86_64`) | Works on 64-bit, 32-bit, and x86_64 Android devices |

> **Data note:** Uninstalling clears all local app data (`allowBackup="false"`, cloud backup and device transfer disabled). Export a backup from **Settings -> Backup and restore** before uninstalling or switching devices.

---

## Build From Source

```bash
git clone https://github.com/IconicAashu/VYRA.git
cd VYRA
flutter pub get
flutter test

# arm64-v8a release APK
flutter build apk --release --target-platform android-arm64

# Universal release APK
flutter build apk --release
```

### Release Signing

For your own signed release builds, supply your keystore values via environment variables or `android/local.properties` (never commit keystores or passwords):

```properties
VYRA_KEYSTORE_PATH=/path/to/your-release.jks
VYRA_KEYSTORE_PASSWORD=your_store_password
VYRA_KEY_ALIAS=your_key_alias
VYRA_KEY_PASSWORD=your_key_password
```

Without these values, Gradle falls back to the debug signing config.

---

## Tech Stack

- **UI & State:** Flutter, Dart, Riverpod, SQLite (`sqflite`), `shared_preferences`
- **Audio & Platform Bridge:** Kotlin native audio engine and platform bridge, `just_audio`, `audio_service`, `audio_session`, Android `MediaSessionCompat`, and `AppWidgetProvider`

---

## Developer & Contact

**Aashu Kumar** ([`@IconicAashu`](https://github.com/IconicAashu))

- Repository: [github.com/IconicAashu/VYRA](https://github.com/IconicAashu/VYRA)
- Releases: [github.com/IconicAashu/VYRA/releases](https://github.com/IconicAashu/VYRA/releases)
- Telegram: [t.me/VCDevlopement](https://t.me/VCDevlopement)
- Email: `aashu@hilmail.co`

---

## License

Copyright (c) 2026 Aashu Kumar (IconicAashu). All rights reserved.

See the [LICENSE](LICENSE) file for details.
