# RootMap — 英语词根地图（原生三端版）

Native Flutter app for **Windows + iOS + Android**, one codebase, sharing the
same content and the same cloud sync.

This is the native counterpart of the web map. It is **not** a web page and
not a PWA: it is a real Flutter project that builds a Windows `.exe`, an
Android `.apk`, and an iOS `.ipa`.

## Content (verified)

- **103 roots, exactly 1500 unique words** — extracted verbatim from the
  exported web map (`~/workspace/your_files/ying-yu-ci-gen-di-tu/ying-yu-ci-gen-di-tu.html`)
  by evaluating its data script in Node and writing
  `assets/data/roots.json`. Root order is preserved (dev roots first).
- Verification: 103 roots, 1500 words, 0 duplicates, every word tuple has
  all 10 fields, 26 dev roots. No CET / 四六级 labels anywhere in the data
  or the app. (One data string contains the characters 六级 inside the
  example sentence for *magnitude* — “这次地震的震级达到了六级” — which is
  an earthquake magnitude, not an exam label, and is kept verbatim from
  the source.)
- Style: black `#0A0A0A` background, orange `#FF7A1A` roots/words,
  teal `#2DD4BF` prefixes, white Chinese text, white line-art scenes.

## Features

- **Map screen** — circular black map, 103 orange root nodes on a ring
  (pinch to zoom), tap a root to enter its territory. Center hub shows
  103 roots / 1500 words. Top HUD: unlocked `x/1500` + progress bar +
  sync status.
- **Territory screen** — one root's words on a ring; unlocked words turn
  solid orange.
- **Word detail** — big split word (teal prefix / orange root / white
  suffix), Chinese meaning, mnemonic hook, line-art scene
  (`CustomPainter`, one icon per scene kind), favorite toggle, notes
  editor, prev/next + same-root chips. Opening a word marks it unlocked.
- **Search** — by English substring or Chinese meaning.
- **Random fly** — shuffle to a random word.
- **Favorites / Notes** — dedicated tabs, sorted by most recently updated.
- **Local persistence** — SQLite (`sqflite` on Android/iOS,
  `sqflite_common_ffi` on Windows) table `word_state`, plus
  SharedPreferences for sync settings. Works fully offline.
- **Cloud sync** — `SyncService` REST client:
  `GET /sync/state`, `POST /sync/state`, last-write-wins per word on
  `updatedAt` (epoch ms). Failed syncs stay dirty and retry on the next
  sync. See `server/` for the reference backends.

## Run

```bash
flutter pub get
flutter run                 # pick a device: Windows / Android / iOS
flutter analyze
flutter test                # data-load tests (103 roots / 1500 words)
```

## Build each platform

| Platform | Command | Requirements |
|---|---|---|
| Windows | `flutter build windows --release` | **Windows host** — cannot be built on Linux/macOS. Output: `build/windows/x64/runner/Release/rootmap.exe` |
| Android | `flutter build apk --release` | Android SDK + JDK 17. Output: `build/app/outputs/flutter-apk/app-release.apk` |
| iOS | `flutter build ipa --release` | **macOS + Xcode** — cannot be built on Linux/Windows. Apple Developer Program membership is **$99/year** for App Store / TestFlight distribution. Unsigned test IPA: `flutter build ios --release --no-codesign` |

GitHub Actions workflows in `.github/workflows/` build all three
(`build-windows.yml`, `build-android.yml`, `build-ios.yml` — iOS runs on a
macOS runner and produces an **unsigned** IPA; add your signing
certificates + provisioning profile as secrets for a signed build).

## Sync server

Point the app at a server in the app: Map screen → cloud icon →
enter the base URL (e.g. `http://192.168.1.10:3000`), or a deployed
Worker URL (e.g. `https://rootmap-sync.<you>.workers.dev`). Leave it
blank for local-only mode.

Two reference backends implement the same two endpoints:

### Option A — Node/Express (`server/express/`)

```bash
cd server/express
npm install
npm start          # listens on PORT (default 3000), persists to data.json
```

### Option B — Cloudflare Worker + D1 (`server/cloudflare-worker/`)

```bash
cd server/cloudflare-worker
npx wrangler d1 create rootmap-sync     # paste the database_id into wrangler.toml
npx wrangler d1 execute rootmap-sync --file=schema.sql
npx wrangler deploy
```

Both merge last-write-wins on `updatedAt`. **No auth is built in** — the
reference servers accept any client. Do not expose one publicly without
adding a shared-secret header check (compare an `Authorization` header
against a server-side secret). No credentials or tokens are hardcoded
anywhere in this project.

## Project layout

```
lib/
  main.dart                  entry point
  theme.dart                 black / orange / teal theme
  models/models.dart         RootEntry, WordEntry, WordState
  data/roots_repository.dart loads assets/data/roots.json
  data/word_state_store.dart SQLite + SharedPreferences
  services/app_state.dart    ChangeNotifier: repo + states + actions
  services/sync_service.dart REST sync, last-write-wins
  widgets/line_scene.dart    CustomPainter line-art scenes
  screens/                   map, territory, word detail, search,
                             favorites/notes, home shell
assets/data/roots.json       103 roots / 1500 words (verbatim source data)
server/express/              reference Node sync server
server/cloudflare-worker/    reference Worker + D1 sync backend
.github/workflows/           Windows / Android / iOS CI builds
test/data_load_test.dart      data-load tests
```

## Verification status (Linux sandbox, 2026-11-19)

- Data: verified by script — **103 roots, 1500 unique words, 0 duplicates**,
  every word tuple complete, 26 dev roots, no CET / 四六级 labels.
- `flutter analyze`: **no issues found**.
- `flutter test`: **4/4 passed** (data load, dev-root order, search, split parts).
- Sync server (`server/express`): verified live — `/health` OK, POST/GET
  `/sync/state` round-trip OK, last-write-wins confirmed (an older
  `updatedAt` from a second device did **not** overwrite a newer favorite
  + note). Worker code passes `node --check`.
- Android APK: **built in this sandbox** (2026-11-19) —
  `build/app/outputs/flutter-apk/app-release.apk`, **49,306,096 bytes**,
  `com.rootmap.rootmap` v1.0.0, label 词根地图, compileSdk 36. Verified
  with `aapt2 dump badging` and `unzip -l`: contains `libapp.so` +
  `libflutter.so` for arm64-v8a, armeabi-v7a, x86_64, and
  `assets/flutter_assets/assets/data/roots.json` (525,399 bytes).
  Built with `./gradlew assembleRelease` (Gradle 8.12, AGP 8.9.1,
  JDK 17) after the sandbox-only workarounds below. No device was
  available in the sandbox, so the APK has **not** been installed or
  run on a phone — install it on a real device to verify runtime
  behaviour.
- Windows `.exe` and iOS `.ipa` were **not** built here: Windows needs a
  Windows host, iOS needs macOS + Xcode + an Apple Developer account
  ($99/year). Use the GitHub Actions workflows or a machine of the
  target platform.

### Sandbox build notes (only relevant inside this Linux sandbox)

Java cannot make TCP connections at all in this sandbox (the sandbox
intercepts JVM sockets), so Gradle/AGP cannot download anything over
the network. The APK was built with these sandbox-only workarounds —
**none of them are needed on a normal machine**, and none of them touch
the project:

- `GRADLE_OPTS="-Djava.net.preferIPv4Stack=true"` — the Gradle daemon
  IPC fails unless the **client** JVM forces IPv4 (the sandbox
  loopback mishandles the daemon's IPv6-mapped socket). The Kotlin
  compile daemon needs the same flag via
  `kotlin.daemon.jvmargs=-Djava.net.preferIPv4Stack=true`.
- All Maven/Gradle dependencies were fetched with `curl` (which works
  through the sandbox egress proxy) into a local Maven-layout repo and
  exposed to every build by a Gradle init script — including the
  Flutter engine JARs (`io.flutter:*_release:1.0.0-<engine-hash>`,
  packaging is `jar`, not `aar`) fetched from
  `storage.googleapis.com/download.flutter.io`, plus their transitive
  AndroidX/Kotlin closure.
- The SDK was completed the same way: platform android-36 (base
  `platform-36_r02.zip`, **not** the `android-36-ext19` variant, whose
  hash is `android-36-ext19` and does not match the `android-36`
  target) and CMake 3.22.1 (`cmake-3.22.1-linux.zip`), both SHA-1
  verified against `repository2-1.xml`, plus the real NDK r27.
- AGP's SDK RepoManager tries to download remote repository lists
  (`repository2-*.xml`, `addons_list-*.xml`) on every target lookup.
  The local copy of `com.android.tools:repository` was patched
  (sandbox-only, originals kept as `.orig`): `RemoteRepoLoaderImpl`
  returns an empty remote-package map, and
  `RemoteListSourceProviderImpl` returns no sources and formats the
  addons-list URL — sdklib passes the unformatted format string
  `addons_list-%d.xml`, whose `%d` makes `new URI()` throw and leaves
  a null provider in the list. The RepoManager then uses only locally
  installed SDK packages.
- Two more sandbox quirks: the Gradle wrapper only trusts a pre-seeded
  distribution if `<dist>.zip.ok` exists next to it, and Java's
  `user.home` is `/root` while `$HOME` is `/home/hatch`, so the
  wrapper cache lives in `/root/.gradle` for JVM-launched tools.
  `android/gradle.properties` caps the daemon heap at `-Xmx2048m`
  (the template's `-Xmx8G` OOMs on small machines).
