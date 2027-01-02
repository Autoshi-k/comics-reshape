# Comics Reshape

[![Tests](https://github.com/Autoshi-k/comics-reshape/actions/workflows/tests.yml/badge.svg)](https://github.com/Autoshi-k/comics-reshape/actions/workflows/tests.yml)

A Mac app that detects the panels on a square comic page and re-lays them out for other platforms
(a vertical scroll strip, and square or portrait posts for social media).

## Privacy

The app collects no data and works offline. See the [privacy policy](docs/privacy.md).

## Run and test

```
swift run ImageInspector     # run from the Swift package
swift test                   # unit tests
```

GitHub Actions runs `swift test` on macOS for every pull request and every push to `main`
(`.github/workflows/tests.yml`).

## Builds

There are two ways to build the app:

| What for | How |
|---|---|
| Sharing a copy with friends | `./scripts/build-app.sh [version] [build]` writes `dist/Comics Reshape.app` and a zip, signed ad-hoc |
| Mac App Store | Open `App/ComicsReshape.xcodeproj` in Xcode and archive (below) |

The Xcode project compiles the same files as the Swift package (`Sources/ImageInspector` and
`Sources/PanelDetection`); it does not have its own copy of the code. App Store-only files live in `App/`:

- `Assets.xcassets`: the app icon, made from `assets/icon.png` in the same rounded-square shape as `scripts/make-icon.swift`. If you change the icon, edit `assets/icon.svg`, then run `swift scripts/render-icon.swift` and `swift scripts/make-appiconset.swift` to regenerate `assets/icon.png` and these PNGs.
- `ComicsReshape.entitlements`: App Sandbox on, plus read/write access to files the user picks. Nothing else.
- `Info.plist`: only `ITSAppUsesNonExemptEncryption = NO`. Everything else (name, version, category, copyright) is in the target's build settings.
- `PrivacyInfo.xcprivacy`: privacy manifest. No tracking, no data collected, and the `UserDefaults` reason `CA92.1` (the app remembers the selected platform). If you start using another API from [Apple's required-reason list](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files/describing-use-of-required-reason-api), add it here.

### Uploading to the Mac App Store

1. Open `App/ComicsReshape.xcodeproj`. Select the **Comics Reshape** target, open **Signing & Capabilities**, and pick your team.
2. Choose **Product → Destination → Any Mac**, then **Product → Archive**.
3. In the Organizer window, click **Validate App**, then **Distribute App → App Store Connect → Upload**.

### Version and build numbers

In the target's **General** tab:

- **Version** (`MARKETING_VERSION`, shown to users): change it for each release, e.g. 1.0, 1.1, 2.0.
- **Build** (`CURRENT_PROJECT_VERSION`): add 1 for **every** upload, including a re-upload after a rejection. App Store Connect refuses a build number it has already seen for that version.

### Sandbox note

The App Store build runs in the App Sandbox, so it keeps its settings and header/footer images in a separate
place from the friend build. Header and footer images need to be set again once in the App Store version.
