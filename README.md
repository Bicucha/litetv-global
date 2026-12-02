# LiteTV Global

LiteTV Global is an English-language home screen for Android TV. Browse and launch apps with the remote, organize your home screen, and add your own live TV sources. The TV catalog starts empty until you add a playlist or your device exposes compatible system TV channels.

## Screenshots

These screenshots were captured on a clean English-language Android TV emulator running LiteTV Global v0.9.16.

![English home screen](screenshots/home.png)

| TV | Apps |
| --- | --- |
| ![Empty TV catalog with playlist import and system TV app actions](screenshots/tv.png) | ![Apps screen and TV banners](screenshots/apps.png) |

| Store | Settings |
| --- | --- |
| ![App catalog with search and categories](screenshots/store.png) | ![English settings](screenshots/settings.png) |

## What you can do

- **Home.** Reorder or hide sections, pin apps and channels, and return to recently opened items. The header shows the time, network and Android VPN status.
- **TV.** Import your own M3U or M3U8 playlist from a URL or a file. Add XMLTV for programme listings. Search channels, mark favorites, and check what's on now and next. Use the built-in Media3 player for IPTV, or open a compatible system TV app. On supported devices, the catalog lists antenna channels the firmware makes available.
- **Apps and Store.** Browse installed apps with TV banners and icons, customize the grid, or open a curated app listing in Google Play or Aurora Store.
- **Settings.** Choose a light or dark theme, change text size and screen margins, and switch decorative animations off. The setup wizard guides you through the available Android options. HDMI, USB APK installation and the default Home selector depend on the device.
- **Ambient Mode.** Start a screen saver by hand or after an idle period, choose a theme and quality, and play supported local videos. Sleep and screen-off depend on the firmware.

## Install

[Download LiteTV Global v0.9.16](https://github.com/Bicucha/litetv-global/releases/tag/v0.9.16).

Choose the universal APK when you're unsure of the device architecture. It includes `armeabi-v7a`, `arm64-v8a` and `x86_64`. The smaller ARM32 APK is intended for devices such as the tested Hartens. Android 7.0 (API 24) is the minimum declared version.

LiteTV Global installs as `com.litetv.launcher.global`, alongside the existing LiteTV app. Android may ask you to reselect your default launcher when another home app is installed. To choose a launcher, open **Settings → System functions → Default launcher** if your firmware supports it. System dialogs and content names supplied by a broadcaster follow their original language. Installed app names use English resources when the app provides them.

## Build from source

Use Flutter 3.44.9, JDK 17, Android SDK Platform 36 and Build Tools 36.0.0. On Windows, SQLite tests also need a compatible `sqlite3.dll` on PATH.

```text
flutter pub get
flutter analyze
flutter test
flutter test --dart-define=LITETV_GLOBAL=true test/global_edition_test.dart
flutter build apk --debug --dart-define=LITETV_GLOBAL=true
```

For a signed v0.9.16 APK, configure `SIGNING_KEYSTORE_PATH`, `SIGNING_KEYSTORE_PASSWORD`, `SIGNING_KEY_ALIAS` and `SIGNING_KEY_PASSWORD`. Then build one of the following:

```text
flutter build apk --release --dart-define=LITETV_GLOBAL=true --build-number=2030
flutter build apk --release --dart-define=LITETV_GLOBAL=true --split-per-abi --target-platform android-arm --build-number=1030
```

Optional bundled Ambient clips are supplied through `LITETV_AMBIENT_ASSETS`. See [media credits](scripts/ambient-sources.json). LiteTV is licensed under [GNU GPL v3](LICENSE) and incorporates code from FLauncher through the Zomp fork.
