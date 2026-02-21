# TensorFlow Lite - keep classes needed for GPU delegate
-keep class org.tensorflow.** { *; }
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.**

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# UCrop - for image_cropper
-dontwarn com.yalantis.ucrop.**
-keep class com.yalantis.ucrop.** { *; }
-keep interface com.yalantis.ucrop.** { *; }

# PostHog Android SDK — prevent R8 from stripping analytics classes
-keep class com.posthog.** { *; }
-keep interface com.posthog.** { *; }
-dontwarn com.posthog.**
