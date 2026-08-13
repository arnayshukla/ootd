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
      userProperties: {'wardrobe_size': wardrobeSize},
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

  static Future<void> trackProfileSetupCompleted() =>
      _capture('profile setup completed');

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

  static Future<void> trackWardrobeImportOpened({
    required String entryPoint,
    required bool resumed,
  }) => _capture('wardrobe import opened', {
    'entry_point': entryPoint,
    'resumed': resumed,
  });

  static Future<void> trackWardrobeImportSourceSelected(String source) =>
      _capture('wardrobe import source selected', {'source': source});

  static Future<void> trackWardrobePhotosSelected({
    required String source,
    required int count,
  }) =>
      _capture('wardrobe photos selected', {'source': source, 'count': count});

  static Future<void> trackWardrobeItemAnalysisCompleted({
    required bool hasSuggestion,
    required int durationMs,
  }) => _capture('wardrobe item analysis completed', {
    'has_suggestion': hasSuggestion,
    'duration_ms': durationMs,
  });

  static Future<void> trackWardrobeItemAnalysisFailed(String reason) =>
      _capture('wardrobe item analysis failed', {'reason': reason});

  static Future<void> trackWardrobeCategoryCorrected() =>
      _capture('wardrobe category corrected');

  static Future<void> trackWardrobeImportResumed(int pendingCount) =>
      _capture('wardrobe import resumed', {'pending_count': pendingCount});

  static Future<void> trackWardrobeImportDiscarded(int pendingCount) =>
      _capture('wardrobe import discarded', {'pending_count': pendingCount});

  static Future<void> trackWardrobeItemsCommitted({
    required String source,
    required int count,
    required int durationMs,
  }) => _capture('wardrobe items committed', {
    'source': source,
    'count': count,
    'duration_ms': durationMs,
  });

  static Future<void> trackFirstLookPrompted({required bool canCompose}) =>
      _capture('first look prompted', {'can_compose': canCompose});

  static Future<void> trackFirstLookStarted() => _capture('first look started');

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

  // ─── Outfit Studio ───────────────────────────────────────────────────────

  static Future<void> trackStudioOpened({
    required String entryPoint,
    required int wardrobeSize,
  }) => _capture('studio opened', {
    'entry_point': entryPoint,
    'wardrobe_size': wardrobeSize,
  });

  static Future<void> trackStudioAnchorSelected({
    required String slot,
    required String category,
  }) =>
      _capture('studio anchor selected', {'slot': slot, 'category': category});

  static Future<void> trackStudioItemAdded({
    required String slot,
    required String category,
  }) => _capture('studio item added', {'slot': slot, 'category': category});

  static Future<void> trackStudioItemRemoved({
    required String slot,
    required String category,
  }) => _capture('studio item removed', {'slot': slot, 'category': category});

  static Future<void> trackStudioItemSwapped({
    required String slot,
    required String category,
  }) => _capture('studio item swapped', {'slot': slot, 'category': category});

  static Future<void> trackStudioSlotPinned({
    required String slot,
    required bool pinned,
  }) => _capture('studio slot pinned', {'slot': slot, 'pinned': pinned});

  static Future<void> trackStudioDraftResumed() =>
      _capture('studio draft resumed');

  static Future<void> trackStudioDraftDiscarded() =>
      _capture('studio draft discarded');

  static Future<void> trackStudioOutfitSaved({
    required String creationMode,
    required int itemCount,
    required int durationMs,
    required int aiInteractionCount,
    required int acceptedSuggestionCount,
  }) => _capture('studio outfit saved', {
    'creation_mode': creationMode,
    'item_count': itemCount,
    'duration_ms': durationMs,
    'ai_interaction_count': aiInteractionCount,
    'accepted_suggestion_count': acceptedSuggestionCount,
  });

  static Future<void> trackAssistantRequested({
    required String action,
    String? targetSlot,
    required int candidateCount,
  }) => _capture('assistant requested', {
    'action': action,
    if (targetSlot != null) 'target_slot': targetSlot,
    'candidate_count': candidateCount,
  });

  static Future<void> trackAssistantSucceeded({
    required String action,
    required int durationMs,
    required int proposalCount,
  }) => _capture('assistant succeeded', {
    'action': action,
    'duration_ms': durationMs,
    'proposal_count': proposalCount,
  });

  static Future<void> trackAssistantFailed({
    required String action,
    required String reason,
  }) => _capture('assistant failed', {'action': action, 'reason': reason});

  static Future<void> trackAssistantProposalAccepted({
    required String action,
    required int changeCount,
  }) => _capture('assistant proposal accepted', {
    'action': action,
    'change_count': changeCount,
  });

  static Future<void> trackAssistantProposalRejected({
    required String action,
    required int changeCount,
  }) => _capture('assistant proposal rejected', {
    'action': action,
    'change_count': changeCount,
  });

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
