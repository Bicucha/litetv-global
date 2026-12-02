# LiteTV Global

LiteTV Global is an English-language home screen for Android TV. Browse and launch apps with the remote, organize your home screen, and add your own live TV sources. The TV catalog starts empty until you add a playlist or your device exposes compatible system TV channels.

## Screenshots

These screenshots were captured on a clean English-language Android TV emulator running LiteTV Global v0.9.17.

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

[Download LiteTV Global v0.9.17](https://github.com/Bicucha/litetv-global/releases/tag/v0.9.17).

Choose the universal APK when you're unsure of the device architecture. It includes `armeabi-v7a`, `arm64-v8a` and `x86_64`. The smaller ARM32 APK is intended for devices such as the tested Hartens. Android 7.0 (API 24) is the minimum declared version.

LiteTV Global installs as `com.litetv.launcher.global`, alongside the existing LiteTV app. Android may ask you to reselect your default launcher when another home app is installed. To choose a launcher, open **Settings → System functions → Default launcher** if your firmware supports it. System dialogs and content names supplied by a broadcaster follow their original language. Installed app names use English resources when the app provides them.

## Compatibility

LiteTV Global targets Android TV 7.0 (API 24) and newer on televisions, boxes, projectors and sticks. The universal APK contains `armeabi-v7a`, `arm64-v8a` and `x86_64`, so one file covers ARM32 televisions, ARM64 boxes and x86 emulators or players.

The launcher asks the device what it can do instead of assuming one vendor:

- **Home button.** Android 10 and newer get the official `ROLE_HOME` request, so the system shows its own confirmation. Android 7 to 9, and firmwares that hide the role, fall back to the system Home settings screen. Vendors that pin their own launcher can still leave the request unanswered.
- **TV inputs.** HDMI tiles are built from `TvInputManager`: only the ports the firmware reports appear, with the labels the firmware gives them. Selecting a port starts a foreground `TvView` session. If the firmware refuses sessions from other apps, the same input is opened through the device TV app, and the system input menu stays as the last step.
- **Live TV.** Works with a playlist you import and with antenna channels when the firmware exposes them through `TvInputManager`. Firmwares that keep channels inside their own app still open through the *Open TV app* action.
- **Device features.** HDMI-CEC, sleep, screen off and USB media stay under firmware control: the app opens the system screens where they exist and reports it when a device does not offer them. Installed app names and system dialogs follow the device language.

## App catalog

The Store tab lists the apps most people install on a TV first: Netflix, YouTube, Prime Video, Disney+, Max, Apple TV, Spotify, YouTube Music, Plex, Jellyfin, Emby, Twitch, Crunchyroll, Tubi, Pluto TV, Paramount+, Peacock, VLC and Kodi. Choosing an app opens its listing in Google Play (Aurora Store when it is the only store present); apps already installed can be launched straight from the dialog.


Use Flutter 3.44.9, JDK 17, Android SDK Platform 36 and Build Tools 36.0.0. On Windows, SQLite tests also need a compatible `sqlite3.dll` on PATH.

```text
flutter pub get
flutter analyze
flutter test
flutter test --dart-define=LITETV_GLOBAL=true test/global_edition_test.dart
flutter build apk --debug --dart-define=LITETV_GLOBAL=true
```

For a signed v0.9.17 APK, configure `SIGNING_KEYSTORE_PATH`, `SIGNING_KEYSTORE_PASSWORD`, `SIGNING_KEY_ALIAS` and `SIGNING_KEY_PASSWORD`. Then build one of the following:

```text
flutter build apk --release --dart-define=LITETV_GLOBAL=true --build-number=2031
flutter build apk --release --dart-define=LITETV_GLOBAL=true --split-per-abi --target-platform android-arm --build-number=1031
```

Flutter adds 1000 to the version code of a split build, so `1031` keeps the same `versionCode 2031` as the universal APK and both files stay interchangeable.

Optional bundled Ambient clips are supplied through `LITETV_AMBIENT_ASSETS`. See [media credits](scripts/ambient-sources.json). LiteTV is licensed under [GNU GPL v3](LICENSE) and incorporates code from FLauncher through the Zomp fork.
