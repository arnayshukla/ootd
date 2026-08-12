fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## iOS

### ios beta

```sh
[bundle exec] fastlane ios beta
```

Push a new beta build to TestFlight

### ios release

```sh
[bundle exec] fastlane ios release
```

Deploy a new version to the App Store

### ios prepare_release

```sh
[bundle exec] fastlane ios prepare_release
```

Prepare the 2.0.0 App Store version with build 20, metadata and screenshots

### ios submit_review

```sh
[bundle exec] fastlane ios submit_review
```

Submit the prepared 2.0.0 version for App Review without releasing it automatically

### ios listing_preview

```sh
[bundle exec] fastlane ios listing_preview
```

Validate the generated App Store listing package without uploading

### ios listing_upload

```sh
[bundle exec] fastlane ios listing_upload
```

Upload listing metadata and screenshots without submitting for review

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
