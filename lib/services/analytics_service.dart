import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import '../core/config/api_config.dart';
import '../core/constants/app_constants.dart';
import '../models/user_profile.dart';

/// Centralized analytics wrapper around PostHog.
///
/// All event names follow the [noun] [verb] convention.
/// No raw PostHog calls should exist outside this class.
class AnalyticsService {
  static bool _initialized = false;

  // ─── Initialization ───────────────────────────────────────────────────────

  static Future<void> init({bool analyticsEnabled = true}) async {
    final config = PostHogConfig(ApiConfig.posthogKey)
      ..host = ApiConfig.posthogHost
      ..captureApplicationLifecycleEvents = true
      ..debug = kDebugMode
      ..flushAt = 20
      ..flushInterval = const Duration(seconds: 30);

    // 5-second timeout — PostHog must never block startup on real devices
    await Posthog()
        .setup(config)
        .timeout(
          const Duration(seconds: 5),
          onTimeout: () => debugPrint('PostHog setup timed out — continuing'),
        );
    _initialized = true;

    if (!analyticsEnabled) {
      await Posthog().disable();
    }
  }

  // ─── Opt in / out ─────────────────────────────────────────────────────────

  /// Call when user turns analytics on in Settings.
  static Future<void> enable() async {
    if (!_initialized) return;
    await Posthog().enable();
  }

  /// Call when user turns analytics off in Settings.
  static Future<void> disable() async {
    if (!_initialized) return;
    await Posthog().disable();
  }

  /// Call on data wipe — clears stored anonymous ID.
  static Future<void> reset() async {
    if (!_initialized) return;
    await Posthog().reset();
  }

  // ─── Identity ─────────────────────────────────────────────────────────────

  /// Identify a user after onboarding or on app resume.
  static Future<void> identify({
    required String deviceId,
    required UserProfile profile,
    int wardrobeSize = 0,
  }) async {
    if (!_initialized) return;
    await Posthog().identify(
      userId: deviceId,
      userProperties: {
        'gender': profile.gender?.label ?? 'unset',
        'age': profile.age,
        'wardrobe_size': wardrobeSize,
      },
      userPropertiesSetOnce: {
        'first_seen': DateTime.now().toIso8601String(),
        'onboarding_items': wardrobeSize,
      },
    );
  }

  // ─── Super properties ─────────────────────────────────────────────────────

  /// Attach dimensions to every subsequent event.
  static Future<void> setSuperProperties({
    required String appVersion,
    required int wardrobeSize,
    required bool cloudSyncEnabled,
  }) async {
    if (!_initialized) return;
    await Posthog().register('app_version', appVersion);
    await Posthog().register(
      'platform',
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
    );
    await Posthog().register('cloud_sync_enabled', cloudSyncEnabled);
    await Posthog().register('wardrobe_size', wardrobeSize);
  }

  // ─── Onboarding ───────────────────────────────────────────────────────────

  static Future<void> trackOnboardingStarted() =>
      _capture('onboarding started');

  static Future<void> trackProfileSetupCompleted({String? gender}) =>
      _capture('profile setup completed', {'gender': gender ?? 'unset'});

  static Future<void> trackWardrobeSetupSelected(String method) =>
      _capture('wardrobe setup selected', {'method': method});

  static Future<void> trackOnboardingCompleted({
    required int itemsAdded,
    required int totalDurationMs,
  }) => _capture('onboarding completed', {
    'items_added': itemsAdded,
    'duration_ms': totalDurationMs,
  });

  // ─── Wardrobe ─────────────────────────────────────────────────────────────

  static Future<void> trackItemAdded({
    required ClothingCategory category,
    String? color,
    required String source,
  }) => _capture('item added', {
    'category': category.label,
    if (color != null) 'color': color,
    'source': source,
  });

  static Future<void> trackItemEdited({
    required ClothingCategory category,
    required List<String> changedFields,
  }) => _capture('item edited', {
    'category': category.label,
    'changed_fields': changedFields.join(','),
  });

  static Future<void> trackItemDeleted(ClothingCategory category) =>
      _capture('item deleted', {'category': category.label});

  static Future<void> trackWardrobeViewed(int itemCount) =>
      _capture('wardrobe viewed', {'item_count': itemCount});

  // ─── Outfits ──────────────────────────────────────────────────────────────

  static Future<void> trackOutfitGenerationStarted(String occasion) =>
      _capture('outfit generation started', {'occasion': occasion});

  static Future<void> trackOutfitGenerationSucceeded({
    required String occasion,
    required int outfitCount,
    required int durationMs,
  }) => _capture('outfit generation succeeded', {
    'occasion': occasion,
    'outfit_count': outfitCount,
    'duration_ms': durationMs,
  });

  static Future<void> trackOutfitGenerationFailed({
    required String occasion,
    required String reason,
  }) => _capture('outfit generation failed', {
    'occasion': occasion,
    'reason': reason,
  });

  static Future<void> trackOutfitSaved({
    required String occasion,
    required int itemCount,
  }) =>
      _capture('outfit saved', {'occasion': occasion, 'item_count': itemCount});

  static Future<void> trackOutfitDeleted() => _capture('outfit deleted');

  static Future<void> trackOutfitMarkedWorn({required int daysSinceCreated}) =>
      _capture('outfit marked worn', {'days_since_created': daysSinceCreated});

  // ─── Trips ────────────────────────────────────────────────────────────────

  static Future<void> trackTripPackingStarted({
    required String destination,
    required int durationDays,
  }) => _capture('trip packing started', {
    'destination': destination,
    'duration_days': durationDays,
  });

  static Future<void> trackTripPackingSucceeded({
    required String destination,
    required int durationDays,
    required int itemsPacked,
    required int outfitsGenerated,
    required int durationMs,
  }) => _capture('trip packing succeeded', {
    'destination': destination,
    'duration_days': durationDays,
    'items_packed': itemsPacked,
    'outfits_generated': outfitsGenerated,
    'duration_ms': durationMs,
  });

  static Future<void> trackTripPackingFailed({
    required String destination,
    required String reason,
  }) => _capture('trip packing failed', {
    'destination': destination,
    'reason': reason,
  });

  // ─── Laundry ──────────────────────────────────────────────────────────────

  static Future<void> trackItemSentToLaundry(ClothingCategory category) =>
      _capture('item sent to laundry', {'category': category.label});

  static Future<void> trackLaundryReset(int itemCount) =>
      _capture('laundry reset', {'items_count': itemCount});

  // ─── Settings ─────────────────────────────────────────────────────────────

  static Future<void> trackCloudSyncEnabled() async {
    if (!_initialized) return;
    await _capture('cloud sync enabled');
    await Posthog().register('cloud_sync_enabled', true);
  }

  static Future<void> trackCloudSyncDisabled() async {
    if (!_initialized) return;
    await _capture('cloud sync disabled');
    await Posthog().register('cloud_sync_enabled', false);
  }

  static Future<void> trackDataWiped() => _capture('data wiped');

  static Future<void> trackTourReplayed() => _capture('tour replayed');

  // ─── Private helper ───────────────────────────────────────────────────────

  static Future<void> _capture(
    String eventName, [
    Map<String, Object>? properties,
  ]) async {
    if (!_initialized) return;
    await Posthog().capture(eventName: eventName, properties: properties);
  }
}
