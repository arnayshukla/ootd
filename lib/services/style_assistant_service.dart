import 'dart:convert';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:http/http.dart' as http;

import '../core/config/api_config.dart';
import '../core/utils/app_logger.dart';
import '../features/studio/application/studio_controller.dart';
import '../features/studio/domain/studio_slot.dart';
import '../models/clothing_item.dart';
import 'analytics_service.dart';
import 'auth_service.dart';
import 'color_service.dart';
import 'database_service.dart';
import 'style_preference_service.dart';

enum AssistantAction { suggestNext, swap, complete, explain }

extension AssistantActionWire on AssistantAction {
  String get wireName => switch (this) {
    AssistantAction.suggestNext => 'suggest_next',
    AssistantAction.swap => 'swap',
    AssistantAction.complete => 'complete',
    AssistantAction.explain => 'explain',
  };
}

class AssistantProposal {
  final Map<StudioSlot, String> changes;
  final String explanation;

  const AssistantProposal({required this.changes, required this.explanation});
}

class AssistantResult {
  final List<AssistantProposal> proposals;
  final int candidateCount;

  const AssistantResult(this.proposals, this.candidateCount);
}

class StyleAssistantService {
  StyleAssistantService._();

  static const consentKey = 'cloud_stylist_consent_v1';

  static bool get hasCloudConsent =>
      DatabaseService.getStylePreference(consentKey) == true;

  static Future<void> grantCloudConsent() =>
      DatabaseService.saveStylePreference(consentKey, true);

  static Future<AssistantResult> request({
    required AssistantAction action,
    required StudioState studio,
    StudioSlot? targetSlot,
  }) async {
    if (!ApiConfig.isConfigured) throw Exception('Backend not configured');
    if (!hasCloudConsent) throw Exception('Cloud stylist consent required');

    final shortlist = _shortlist(action, studio, targetSlot);
    if (action != AssistantAction.explain && shortlist.isEmpty) {
      throw Exception('No available pieces match this request');
    }

    await AnalyticsService.trackAssistantRequested(
      action: action.wireName,
      targetSlot: targetSlot?.name,
      candidateCount: shortlist.length,
    );
    final stopwatch = Stopwatch()..start();

    try {
      final response = await _post({
        'action': action.wireName,
        'targetSlot': targetSlot?.name,
        'occasion': studio.occasion.label,
        'timeOfDay': studio.timeOfDay.label,
        if (studio.instruction.trim().isNotEmpty)
          'instruction': studio.instruction.trim(),
        'canvas': studio.items.entries.map((entry) {
          final item = DatabaseService.getClothingItem(entry.value)!;
          return _itemJson(
            item,
            slot: entry.key,
            pinned: studio.pinnedSlots.contains(entry.key),
          );
        }).toList(),
        'candidates': shortlist.map((candidate) {
          final item = candidate.$2;
          final json = _itemJson(item, slot: candidate.$1, pinned: false);
          json['outfitCount'] = _outfitCount(item.id);
          json['isFavorite'] = item.isFavorite;
          return json;
        }).toList(),
      });

      final proposals = _parseAndValidate(
        response,
        action: action,
        studio: studio,
        targetSlot: targetSlot,
        candidates: shortlist,
      );
      if (proposals.isEmpty) {
        throw Exception('The stylist returned no usable ideas');
      }
      stopwatch.stop();
      await AnalyticsService.trackAssistantSucceeded(
        action: action.wireName,
        durationMs: stopwatch.elapsedMilliseconds,
        proposalCount: proposals.length,
      );
      return AssistantResult(proposals, shortlist.length);
    } catch (error) {
      stopwatch.stop();
      await AnalyticsService.trackAssistantFailed(
        action: action.wireName,
        reason: _failureReason(error),
      );
      rethrow;
    }
  }

  static List<(StudioSlot, ClothingItem)> _shortlist(
    AssistantAction action,
    StudioState studio,
    StudioSlot? targetSlot,
  ) {
    if (action == AssistantAction.explain) return const [];
    final currentIds = studio.items.values.toSet();
    final slots = action == AssistantAction.complete
        ? _missingRequiredSlots(studio)
        : <StudioSlot>[if (targetSlot != null) targetSlot];
    final result = <(StudioSlot, ClothingItem)>[];
    for (final slot in slots) {
      final candidates =
          DatabaseService.getAvailableItems()
              .where(
                (item) =>
                    !currentIds.contains(item.id) &&
                    slot.accepts(item.category),
              )
              .toList()
            ..sort((a, b) => _rank(b).compareTo(_rank(a)));
      final limit = action == AssistantAction.complete ? 8 : 12;
      result.addAll(candidates.take(limit).map((item) => (slot, item)));
      if (result.length >= 32) break;
    }
    return result.take(32).toList();
  }

  static List<StudioSlot> _missingRequiredSlots(StudioState studio) {
    if (studio.canSave || studio.items.containsKey(StudioSlot.onePiece)) {
      return const [];
    }
    return [
      if (!studio.items.containsKey(StudioSlot.upperBody)) StudioSlot.upperBody,
      if (!studio.items.containsKey(StudioSlot.lowerBody)) StudioSlot.lowerBody,
    ];
  }

  static double _rank(ClothingItem item) {
    final recency = item.lastWornAt == null
        ? 1000.0
        : DateTime.now().difference(item.lastWornAt!).inDays.toDouble();
    return StylePreferenceService.scoreForItem(item.id) * 1000 +
        (item.isFavorite ? 100 : 0) -
        _outfitCount(item.id) * 10 +
        recency.clamp(0, 365);
  }

  static int _outfitCount(String itemId) => DatabaseService.getAllOutfits()
      .where((outfit) => outfit.itemIds.contains(itemId))
      .length;

  static Map<String, dynamic> _itemJson(
    ClothingItem item, {
    required StudioSlot slot,
    required bool pinned,
  }) => {
    'slot': slot.name,
    'itemId': item.id,
    'type': item.category.label,
    'color': ColorService.safeColorName(item.dominantColor),
    'material': item.material?.label ?? 'Unknown',
    'style': item.style?.label ?? 'Unknown',
    'fit': item.fit?.label ?? 'Unknown',
    if (pinned) 'pinned': true,
  };

  static Future<Map<String, dynamic>> _post(Map<String, dynamic> body) async {
    final headers = await AuthService.authHeaders();
    try {
      final token = await FirebaseAppCheck.instance.getToken();
      if (token != null) headers['X-Firebase-AppCheck'] = token;
    } catch (error) {
      AppLogger.w('Failed to get App Check token: $error');
    }
    final response = await http.post(
      Uri.parse('${ApiConfig.backendUrl}/api/outfits/assist'),
      headers: headers,
      body: jsonEncode(body),
    );
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 || decoded['success'] != true) {
      throw Exception(decoded['error']?.toString() ?? 'Stylist request failed');
    }
    return decoded;
  }

  static List<AssistantProposal> _parseAndValidate(
    Map<String, dynamic> response, {
    required AssistantAction action,
    required StudioState studio,
    required StudioSlot? targetSlot,
    required List<(StudioSlot, ClothingItem)> candidates,
  }) {
    final raw = ((response['data'] as Map?)?['proposals'] as List?) ?? const [];
    final candidateSlots = {
      for (final candidate in candidates) candidate.$2.id: candidate.$1,
    };
    final proposals = <AssistantProposal>[];
    for (final value in raw.take(3)) {
      if (value is! Map) continue;
      final rawChanges = value['changes'];
      if (rawChanges is! List) continue;
      final changes = <StudioSlot, String>{};
      var valid = true;
      for (final rawChange in rawChanges) {
        if (rawChange is! Map) {
          valid = false;
          break;
        }
        final slot = StudioSlot.values
            .where((value) => value.name == rawChange['slot'])
            .firstOrNull;
        final itemId = rawChange['itemId']?.toString();
        final item = itemId == null
            ? null
            : DatabaseService.getClothingItem(itemId);
        if (slot == null ||
            item == null ||
            !item.isAvailable ||
            candidateSlots[itemId] != slot ||
            !slot.accepts(item.category) ||
            studio.pinnedSlots.contains(slot) ||
            studio.items.values.contains(itemId) ||
            changes.values.contains(itemId)) {
          valid = false;
          break;
        }
        changes[slot] = itemId!;
      }
      if (!valid) continue;
      if (action == AssistantAction.explain && changes.isNotEmpty) continue;
      if (action != AssistantAction.explain && changes.isEmpty) continue;
      if ((action == AssistantAction.suggestNext ||
              action == AssistantAction.swap) &&
          (changes.length != 1 || !changes.containsKey(targetSlot))) {
        continue;
      }
      if (action == AssistantAction.complete &&
          changes.keys.any(studio.items.containsKey)) {
        continue;
      }
      proposals.add(
        AssistantProposal(
          changes: changes,
          explanation: value['explanation']?.toString() ?? '',
        ),
      );
    }
    return proposals;
  }

  static String _failureReason(Object error) {
    final message = error.toString().toLowerCase();
    if (message.contains('rate')) return 'rate_limited';
    if (message.contains('socket') || message.contains('network')) {
      return 'offline';
    }
    if (message.contains('usable') || message.contains('empty')) {
      return 'invalid_response';
    }
    return 'request_failed';
  }
}
