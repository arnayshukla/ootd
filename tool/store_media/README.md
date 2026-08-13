# OOTD store-media generator

This package turns the versioned source contract in `store_media/manifest.yaml` into launcher sources, store screenshots, promotional graphics, a review page and an upload-ready archive.

## First-time setup

```sh
npm --prefix tool/store_media install
npm --prefix tool/store_media run media:brand
dart run flutter_launcher_icons
```

## Complete package

```sh
npm --prefix tool/store_media run media:all
```

The default capture path uses Flutter's deterministic widget renderer. It never starts Firebase, authentication, analytics, sync, cloud calls or the production Hive boxes. Raw captures and rendered binaries are written below `build/store_media` and are ignored by Git.

To capture on native simulator or emulator profiles instead, set the matching device variables from the manifest and add `--native`:

```sh
STORE_MEDIA_IOS_PHONE_DEVICE=<flutter-device-id> \
  npm --prefix tool/store_media run media:capture -- --target=app_store_iphone_69 --native
```

## Individual commands

- `media:capture` renders all privacy-safe Flutter scenes.
- `media:render` adds editorial captions, frames and promotional graphics.
- `media:validate` checks dimensions, opacity, required files and store text limits.
- `media:preview` creates `build/store_media/preview.html` for human review.
- `media:package` fills ignored Fastlane directories and writes a versioned ZIP.
- `media:brand` renders PNG icon sources from the tracked SVG masters.

External listing mutation remains guarded. Generate and review the package first, then run the relevant Fastlane `listing_upload` lane with `UPLOAD_LISTING=true`. Neither listing lane submits a binary or a release for review.
