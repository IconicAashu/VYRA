<div align="center">
  <img src="assets/branding/vyra_icon.png" alt="VYRA" width="96" />

  <h1>VYRA</h1>

  <p>Offline-first, minimalist Android music player built with Flutter.</p>

  <p>
    <a href="https://github.com/IconicAashu/VYRA/releases/tag/v5.0.0">
      <img src="https://img.shields.io/badge/version-v5.0.0-111114?style=flat-square" alt="Version v5.0.0" />
    </a>
    <img src="https://img.shields.io/badge/platform-Android-111114?style=flat-square" alt="Platform Android" />
    <img src="https://img.shields.io/badge/stack-Flutter%20%26%20Kotlin-111114?style=flat-square" alt="Stack Flutter and Kotlin" />
    <a href="https://github.com/IconicAashu/VYRA/releases/latest">
      <img src="https://img.shields.io/badge/release-latest-111114?style=flat-square" alt="Latest Release" />
    </a>
  </p>
</div>

---

## Screenshots

<div align="center">
  <table>
    <tr>
      <td align="center"><img src="Screenshot/home.jpg" alt="Home" width="210" /><br /><sub><b>Home</b></sub></td>
      <td align="center"><img src="Screenshot/songs.jpg" alt="Songs" width="210" /><br /><sub><b>Songs</b></sub></td>
      <td align="center"><img src="Screenshot/library.jpg" alt="Library" width="210" /><br /><sub><b>Library</b></sub></td>
      <td align="center"><img src="Screenshot/player.jpg" alt="Classic Player" width="210" /><br /><sub><b>Player</b></sub></td>
    </tr>
  </table>
</div>

---

## Key Highlights

- **Playback & Players:** Dual `Classic` and `Immersive` player layouts, smooth sheet open/close handoff into the persistent floating mini-player (with swipe-down dismiss), plus a 9-band equalizer and audio effects.
- **True Per-Song Artwork:** Direct embedded cover extraction (`APIC`, `covr`, `METADATA_BLOCK_PICTURE`) per audio file, aspect-ratio-safe `BoxFit.cover` cropping, and file-identity cache keys (`artwork_cache_v2`) so downloaded tracks in shared folders never borrow each other's covers.
- **Synced Lyrics:** Live synchronized lyrics with romanization, translation, and an in-player lyrics search card.
- **Listening Insights & Wrapped:** Local listening stats, streaks, hourly activity chart, listening history, and exportable Yearly Wrapped share cards (`VYRA by Aashu`).
- **Clean Design:** Icon-only 4-tab floating glass dock (`Home`, `Songs`, `Library`, `Search`), monochrome Settings, full Light & Dark parity, edge-to-edge system bars, and zero ads.
- **Local Backup & Updates:** Native Android Save-As / Open `v2` JSON backup (playlists, custom playlist covers, favorites, listening history, stats, EQ presets, and settings) with multi-key track re-matching after reinstall, plus in-app GitHub release update checks.

---

## Download (v5.0.0)

Get signed builds from the [v5.0.0 Release](https://github.com/IconicAashu/VYRA/releases/tag/v5.0.0):

| File | Size | Target |
| --- | --- | --- |
| `VYRA-v5.0.0-arm64.apk` | `24.05 MB` | Recommended for most modern 64-bit Android phones (`arm64-v8a`) |
| `VYRA-v5.0.0.apk` | `62.1 MB` | Universal (`arm64-v8a`, `armeabi-v7a`, `x86_64`) for older devices and emulators |

> **Upgrade note:** Starting with v5.0.0, uninstalling clears all local app data completely (`allowBackup="false"`, cloud backup and device transfer disabled). Export a backup from **Settings → Backup and restore** before uninstalling.

---

## Tech Stack & Project Structure

- **UI & State:** Flutter, Dart, Riverpod, SQLite (`sqflite`), `shared_preferences`
- **Audio & Platform Bridge:** Kotlin native MethodChannel (`MediaMetadataRetriever`, scoped-storage pickers, audio focus & DSP), `just_audio`, `audio_service`, `audio_session`

```text
VYRA/
├── lib/                 # Flutter UI, Riverpod state, backup service, players & lyrics
├── android/             # Android Gradle config, manifest, Kotlin native bridge & resources
├── assets/
│   ├── branding/        # Repository hero icon (vyra_icon.png)
│   └── images/          # In-app icons & splash logo
├── Screenshot/          # App showcase screenshots & minimal white icon
├── test/                # Unit and multi-viewport widget tests
├── pubspec.yaml
└── analysis_options.yaml
```

---

## Build From Source

```bash
git clone https://github.com/IconicAashu/VYRA.git
cd VYRA
flutter pub get
flutter test

# Universal release APK
flutter build apk --release

# arm64-v8a only release APK
flutter build apk --release --target-platform android-arm64
```

### Release Signing

For your own signed release builds, supply your keystore values via environment variables or `android/local.properties` (never commit keystores or credentials):

```properties
VYRA_KEYSTORE_PATH=/path/to/your-release.jks
VYRA_KEYSTORE_PASSWORD=your_store_password
VYRA_KEY_ALIAS=your_key_alias
VYRA_KEY_PASSWORD=your_key_password
```

Without those values, Gradle falls back to the debug signing config.

---

## Legacy Native Code

The pre-v5 native Android codebase is archived on the `legacy-native` branch. The `main` branch hosts the Flutter/Dart v5.0.0 codebase.

---

<div align="center">
  <sub>Built by <a href="https://github.com/IconicAashu">Aashu Kumar (@IconicAashu)</a></sub>
</div>
