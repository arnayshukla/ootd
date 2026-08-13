fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## Android

### android beta

```sh
[bundle exec] fastlane android beta
```

Submit a new Beta Build to Google Play Internal Track

### android release

```sh
[bundle exec] fastlane android release
```

Submit a new Release Build to Google Play Production Track

### android closed

```sh
[bundle exec] fastlane android closed
```

Roll out OOTD 2.0.0 build 20 to the existing Alpha closed test

### android listing_preview

```sh
[bundle exec] fastlane android listing_preview
```

Validate the generated Play Store listing package without uploading

### android listing_upload

```sh
[bundle exec] fastlane android listing_upload
```

Upload Play Store listing metadata and images without changing a release

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
