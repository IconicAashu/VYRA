# VYRA

**VYRA** is an offline-first Android music player built with Kotlin, Jetpack Compose, Material 3, and Media3 (ExoPlayer). It focuses on clean typography, fluid navigation, local library management, and synchronized lyrics.

---

## Key Features

- **Offline Local Music Library**: Scans device audio via MediaStore, organizes Songs, Albums, Artists, Folders, Favorites, Pinned tracks, Recently Played, Recently Added, and Smart Mixes.
- **Media3 Playback & Background Service**: Gap-free local playback with `PlaybackService`, MediaSession integration, Android media notification & lock screen controls (Previous, Play/Pause, Next), 5-band Equalizer, Playback Speed, Crossfade, Sound Check, and Sleep Timer.
- **Mini Player & Immersive Player**:
  - Compact Mini Player with Previous, Play/Pause, and Next controls, progress bar, and spatial expand/collapse transition into the Immersive Player.
  - Supports **Rounded Artwork** (`22dp` rounded corners) and **Immersive Artwork** (edge-to-edge full-bleed) styles.
- **Smart Lyrics System**:
  - Priority lookup: cached/imported lyrics → read-only embedded audio tags (ID3v2 `USLT`/`SYLT`, MP4 `©lyr`) → local `.lrc` / `.txt` sidecar files.
  - Optional online search via LRCLIB (`https://lrclib.net`) with manual candidate review and local offline caching.
  - Centered 3–4 word visual phrase grouping, smooth active-line highlight, auto-scroll centering, tap-to-seek, and manual scroll pause/resume (`Follow Lyrics`).
- **Personalization & Themes**:
  - `System Default`, `Light Mode`, and `Dark Mode`.
  - 6 Accent Color presets (`Violet`, `Blue`, `Teal`, `Green`, `Orange`, `Rose`).
  - Optional first-launch Welcome screen (`Show Welcome on Next Launch` toggle in Settings).
- **GitHub Releases Update Checker**: Built-in `Check for Updates` engine (`GitHubUpdateManager`) with semantic version comparison, SHA-256 verification, and package/signing certificate validation once repository coordinates are configured in `VyraUpdateConfig`.

---

## Tech Stack

- **Language**: Kotlin
- **UI**: Jetpack Compose + Material 3 + Navigation Compose
- **Audio & Media**: AndroidX Media3 (`exoplayer`, `session`, `ui`, `common`)
- **DI & Persistence**: Hilt, Room, DataStore Preferences
- **Image Loading**: Coil Compose
- **Build System**: Gradle Kotlin DSL (AGP, KSP)

---

## Requirements

- **Android Studio**: Ladybug (2024.2.1) or newer recommended
- **JDK**: Java 17
- **Android SDK**: `compileSdk = 35`, `targetSdk = 35`, `minSdk = 26`

---

## Building the Project

### 1. Open in Android Studio
1. Extract `VYRA-v1.0.0-Complete-Project.zip`.
2. Open the extracted `VYRA-v1.0.0-Complete-Project` folder in Android Studio.
3. Let Gradle sync (`local.properties` with your `sdk.dir` will be generated automatically by Android Studio).

### 2. Build a Debug APK
From the project root:
```bash
./gradlew assembleDebug
```
On Windows:
```powershell
.\gradlew.bat assembleDebug
```
Output: `app/build/outputs/apk/debug/app-debug.apk`

### 3. Configure Release Signing & Build a Signed Release APK
Never commit keystores or signing passwords to version control. Configure your own keystore using **either** `local.properties` or environment variables:

- `VYRA_KEYSTORE_PATH`: Absolute path to your `.jks` or `.keystore` file
- `VYRA_KEYSTORE_PASSWORD`: Keystore password
- `VYRA_KEY_ALIAS`: Key alias
- `VYRA_KEY_PASSWORD`: Key password

Example (`local.properties`, which is gitignored):
```properties
sdk.dir=C\:\\AndroidSdk
VYRA_KEYSTORE_PATH=C\:\\path\\to\\your-release.jks
VYRA_KEYSTORE_PASSWORD=your_store_password
VYRA_KEY_ALIAS=your_alias
VYRA_KEY_PASSWORD=your_key_password
```

Then build the signed release APK (with R8 minification and resource shrinking enabled):
```bash
./gradlew assembleRelease
```
Output: `app/build/outputs/apk/release/app-release.apk`

---

## Installation

1. Transfer `app-release.apk` to an Android 8.0+ (API 26+) device.
2. Open the APK file and allow installation from the source if prompted.
3. Grant audio/media library permission on first launch to scan local music.

---

## Version Information

- **App Name**: VYRA
- **Package ID**: `com.vyra.music`
- **Version Name**: `1.0.0`
- **Version Code**: `1`
- **Developer**: Aashu Kumar (`https://github.com/IconicAashu`)
