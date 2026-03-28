#!/bin/bash
# OOTD Unified Deployment Script
# Usage: ./deploy.sh [beta|release] [android|ios|both]

set -e # Stop execution if any command fails

LANE=${1:-beta} # Default to beta if no argument provided
PLATFORM=${2:-both} # Default to both if no argument provided

echo "=========================================="
echo "🚀 Starting OOTD Automated Deployment ($LANE track)..."
echo "=========================================="

if [ "$PLATFORM" = "both" ] || [ "$PLATFORM" = "android" ]; then
    echo ""
    echo "📱 PHASE 1: ANDROID DEPLOYMENT"
    echo "------------------------------------------"
    echo "📦 Building Android AppBundle..."
    flutter build appbundle --release

    echo "☁️  Uploading Android build via Fastlane ($LANE)..."
    cd android
    fastlane $LANE
    cd ..
    echo "✅ Android Deployment Finished!"
fi

if [ "$PLATFORM" = "both" ] || [ "$PLATFORM" = "ios" ]; then
    echo ""
    echo "🍎 PHASE 2: IOS DEPLOYMENT"
    echo "------------------------------------------"
    echo "🧹 Cleaning build artifacts..."
    flutter clean
    flutter pub get
    # Re-run pod install to pick up podspec changes (source_files, xcconfig, etc.)
    cd ios && pod install && cd ..

    echo "📦 Building iOS IPA..."
    flutter build ipa --release

    echo "☁️  Uploading iOS build via Fastlane ($LANE)..."
    cd ios
    fastlane $LANE
    cd ..
    echo "✅ iOS Deployment Finished!"
fi

echo ""
echo "🎉 ALL DONE! Your $LANE builds are processing in the stores."
