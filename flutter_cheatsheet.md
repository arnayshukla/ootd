# OOTD — Flutter Build & Device Cheatsheet

---

## Simulators & Emulators

```bash
# List available simulators/emulators
flutter devices

# Run on iOS simulator (picks a booted one, or boots default)
flutter run

# Run on a specific iOS simulator
flutter devices                          # grab the simulator id
flutter run -d <simulator-id>

# Run on Android emulator
flutter emulators --launch <emulator-id>
flutter run -d emulator-5554
```

---

## Run on Physical Devices (Debug)

```bash
# iOS — Arnay's iPhone (wireless)
flutter run -d 00008120-000C28160CE3C01E

# Android — wireless (connect first, see section below)
flutter run -d <android-device-id>
```

---

## Release Builds on Physical Devices

```bash
# iOS release on Arnay's iPhone (wireless)
flutter run --release -d 00008120-000C28160CE3C01E
# If wireless fails: open ios/Runner.xcworkspace → Product > Run

# Android release on connected device
flutter run --release -d <android-device-id>
```

---

## Build Artifacts

```bash
# Android APK (direct install / sideload)
flutter build apk --release

# Android App Bundle (Play Store)
flutter build appbundle --release

# iOS IPA (App Store / TestFlight)
flutter build ipa --release
# Output: build/ios/archive/Runner.xcarchive
# Upload via: open -a "Transporter" or Xcode Organizer
```

Output paths:
| Artifact | Path |
|---|---|
| APK | `build/app/outputs/flutter-apk/app-release.apk` |
| AAB | `build/app/outputs/bundle/release/app-release.aab` |
| IPA | `build/ios/ipa/*.ipa` |

---

## Increment App Version

Version format in `pubspec.yaml`:
```yaml
version: 1.0.1+3
#         ↑   ↑
#     semver  build number (versionCode / CFBundleVersion)
```

**Steps:**
1. Open `pubspec.yaml` — update `version: X.Y.Z+N`
   - Bump `X.Y.Z` for user-visible release (e.g. `1.0.1` → `1.0.2`)
   - Increment `+N` **every time** you upload to Play Console or App Store Connect (e.g. `+3` → `+4`)

2. Flutter propagates this automatically to:
   - **Android**: `versionName` + `versionCode` in `build.gradle` (via `flutter.versionName` / `flutter.versionCode`)
   - **iOS**: `CFBundleShortVersionString` + `CFBundleVersion` in `Info.plist`

> [!IMPORTANT]
> Play Store and App Store both **reject** uploads with a build number ≤ the last accepted upload. Always increment `+N` before building a release artifact.

---

## Android Wireless Debugging (ADB)

### Pair (one-time per network/device)

1. On Android device: **Settings → Developer Options → Wireless Debugging → Pair device with pairing code**
2. Note the IP, port, and 6-digit code shown on screen

```bash
adb pair <IP>:<PAIRING-PORT>
# Enter the 6-digit code when prompted
```

### Connect (each session)

1. In **Wireless Debugging**, note the IP:Port shown on the main screen (different from pairing port)

```bash
adb connect <IP>:<PORT>
adb devices   # confirm it shows up
```

### Then run Flutter on it

```bash
flutter devices                # grab the device id (usually IP:PORT)
flutter run -d <IP:PORT>
flutter run --release -d <IP:PORT>
```

### Disconnect

```bash
adb disconnect <IP:PORT>
```

---

## Useful One-Liners

```bash
# Clean build (fixes most weird build errors)
flutter clean && flutter pub get

# Check analyze before building
flutter analyze

# Check current version
grep "^version:" pubspec.yaml
```
