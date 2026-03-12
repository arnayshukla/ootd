import '../core/utils/app_logger.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../models/clothing_item.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'analytics_service.dart';
import 'auth_service.dart';
import 'database_service.dart';

/// Service for AI outfit generation via backend proxy
class LLMOutfitService {
  static Future<List<Map<String, dynamic>>> generateOutfits({
    required String occasion,
    required List<ClothingItem> wardrobe,
    double? bmi,
    double? height,
    double? weight,
    String? gender,
    String? timeOfDay,
    int? age,
    String? customInstructions,
  }) async {
    if (!ApiConfig.isConfigured) {
      throw Exception('Backend not configured');
    }

    if (wardrobe.length < 2) {
      await AnalyticsService.trackOutfitGenerationFailed(
        occasion: occasion,
        reason: 'no_items',
      );
      throw Exception('Need at least 2 items in wardrobe');
    }

    await AnalyticsService.trackOutfitGenerationStarted(occasion);
    final stopwatch = Stopwatch()..start();

    final wardrobeData = _buildWardrobeData(wardrobe);

    try {
      final response = await _callBackendProxy(
        occasion,
        wardrobeData,
        bmi,
        height,
        weight,
        gender,
        timeOfDay,
        age,
        customInstructions,
      );

      final results = _parseResponse(response, wardrobe);
      stopwatch.stop();
      await AnalyticsService.trackOutfitGenerationSucceeded(
        occasion: occasion,
        outfitCount: results.length,
        durationMs: stopwatch.elapsedMilliseconds,
      );
      return results;
    } catch (e) {
      stopwatch.stop();
      await AnalyticsService.trackOutfitGenerationFailed(
        occasion: occasion,
        reason: 'api_error',
      );
      rethrow;
    }
  }

  static List<Map<String, dynamic>> _buildWardrobeData(
    List<ClothingItem> items,
  ) {
    final allOutfits = DatabaseService.getAllOutfits();

    return items.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;

      final outfitCount = allOutfits
          .where((o) => o.itemIds.contains(item.id))
          .length;

      return <String, dynamic>{
        'id': 'item_$index',
        'type': item.category.label,
        'color': item.dominantColor ?? 'Unknown',
        'material': item.material?.label ?? 'Unknown',
        'style': item.style?.label ?? 'Casual',
        'fit': item.fit?.label ?? 'Regular',
        'notes': item.notes ?? '',
        if (item.brand != null) 'brand': item.brand!,
        'outfitCount': outfitCount,
        'isFavorite': item.isFavorite,
      };
    }).toList();
  }

  static Future<String> _callBackendProxy(
    String occasion,
    List<Map<String, dynamic>> wardrobe,
    double? bmi,
    double? height,
    double? weight,
    String? gender,
    String? timeOfDay,
    int? age,
    String? customInstructions,
  ) async {
    final requestBody = {
      'occasion': occasion,
      'wardrobe': wardrobe,
      if (bmi != null) 'bmi': bmi,
      if (height != null) 'height': height,
      if (weight != null) 'weight': weight,
      if (gender != null) 'gender': gender,
      if (timeOfDay != null) 'timeOfDay': timeOfDay,
      if (age != null) 'age': age,
      if (customInstructions != null && customInstructions.trim().isNotEmpty)
        'customInstructions': customInstructions.trim(),
    };

    AppLogger.d('LLM: Calling backend proxy at ${ApiConfig.backendUrl}...');

    final headers = await AuthService.authHeaders();

    try {
      final appCheckToken = await FirebaseAppCheck.instance.getToken();
      if (appCheckToken != null) {
        headers['X-Firebase-AppCheck'] = appCheckToken;
      }
    } catch (e) {
      AppLogger.w('Failed to get AppCheck token: $e');
    }

    final response = await http.post(
      Uri.parse('${ApiConfig.backendUrl}/api/outfits/generate'),
      headers: headers,
      body: jsonEncode(requestBody),
    );

    if (response.statusCode != 200) {
      AppLogger.w('Backend Error: ${response.body}');
      // Parse the body to surface the real validation message to the user
      try {
        final errData = jsonDecode(response.body) as Map<String, dynamic>;
        final details = errData['details'] as List<dynamic>?;
        if (details != null && details.isNotEmpty) {
          // e.g. [{"field":"age","message":"\"age\" must be >= 13"}]
          final msgs = details
              .map((d) => (d as Map)['message']?.toString() ?? '')
              .where((m) => m.isNotEmpty)
              .join('. ');
          throw Exception(msgs);
        }
        final msg = errData['error']?.toString() ?? 'Request failed';
        throw Exception(msg);
      } catch (parseErr) {
        if (parseErr is Exception) rethrow;
        throw Exception('Request failed (${response.statusCode})');
      }
    }

    final data = jsonDecode(response.body);

    if (data['success'] != true) {
      throw Exception(data['error']?.toString() ?? 'Unknown error from server');
    }

    final outfitData = data['data'];
    final text = jsonEncode(outfitData);

    AppLogger.d('LLM: Received response from backend (${text.length} chars)');
    return text;
  }

  /// Parse LLM response and map to real items.
  /// Returns a list of outfit maps, each containing:
  ///   - 'name': String
  ///   - 'items': List of ClothingItem
  ///   - 'reasoning': String (legacy single-string)
  ///   - 'formula': String?
  ///   - 'rank': int?
  ///   - 'occasionFit': String?
  ///   - 'silhouetteLogic': String?
  ///   - 'colorLogic': String?
  ///   - 'comfortPracticality': String?
  static List<Map<String, dynamic>> _parseResponse(
    String responseText,
    List<ClothingItem> wardrobe,
  ) {
    try {
      // Remove markdown code blocks if present
      String cleanJson = responseText.trim();
      if (cleanJson.startsWith('```json')) {
        cleanJson = cleanJson.substring(7);
      }
      if (cleanJson.startsWith('```')) {
        cleanJson = cleanJson.substring(3);
      }
      if (cleanJson.endsWith('```')) {
        cleanJson = cleanJson.substring(0, cleanJson.length - 3);
      }
      cleanJson = cleanJson.trim();

      final data = jsonDecode(cleanJson) as Map<String, dynamic>;
      final outfitsJson = data['outfits'] as List;

      final results = <Map<String, dynamic>>[];

      for (final outfitJson in outfitsJson) {
        final itemIds = (outfitJson['item_ids'] as List).cast<String>();
        final name = outfitJson['name'] as String;

        // Parse reasoning — can be a string (legacy) or object (v2)
        String legacyReasoning;
        String? occasionFit;
        String? silhouetteLogic;
        String? colorLogic;
        String? comfortPracticality;

        final rawReasoning = outfitJson['reasoning'];
        if (rawReasoning is Map<String, dynamic>) {
          // v2 structured reasoning
          occasionFit = rawReasoning['occasion_fit'] as String?;
          silhouetteLogic = rawReasoning['silhouette_logic'] as String?;
          colorLogic = rawReasoning['color_logic'] as String?;
          comfortPracticality = rawReasoning['comfort_practicality'] as String?;
          legacyReasoning = outfitJson['legacy_reasoning'] as String? ?? '';
        } else {
          // Legacy string reasoning
          legacyReasoning = rawReasoning as String? ?? '';
        }

        final formula = outfitJson['formula'] as String?;
        final rank = outfitJson['rank'] as int?;

        // Map internal IDs to real items
        final items = <ClothingItem>[];
        AppLogger.d('LLM: Mapping item IDs: $itemIds');
        for (final itemId in itemIds) {
          try {
            final index = int.parse(itemId.replaceAll('item_', ''));
            AppLogger.d(
              'LLM: Item ID $itemId -> index $index (wardrobe size: ${wardrobe.length})',
            );
            if (index < wardrobe.length) {
              items.add(wardrobe[index]);
              AppLogger.d('LLM: Added item: ${wardrobe[index].category.label}');
            } else {
              AppLogger.d('LLM: Index $index out of bounds!');
            }
          } catch (e) {
            AppLogger.e('LLM: Error parsing item ID $itemId: $e');
          }
        }

        AppLogger.d('LLM: Outfit "$name" has ${items.length} items');
        if (items.length >= 2) {
          results.add({
            'name': name,
            'items': items,
            'reasoning': legacyReasoning,
            'formula': formula,
            'rank': rank,
            'occasionFit': occasionFit,
            'silhouetteLogic': silhouetteLogic,
            'colorLogic': colorLogic,
            'comfortPracticality': comfortPracticality,
          });
        } else {
          AppLogger.d('LLM: Skipping outfit - not enough items (need >= 2)');
        }
      }

      // Filter out invalid outfits before returning
      final validOutfits = results
          .where(
            (outfit) => _isValidOutfit(outfit['items'] as List<ClothingItem>),
          )
          .toList();

      AppLogger.d('LLM: Parsed ${validOutfits.length} valid outfits');
      return validOutfits;
    } catch (e) {
      AppLogger.e('LLM: Parse error: $e');
      AppLogger.d('Response was: $responseText');
      return [];
    }
  }

  /// Validate outfit completeness.
  /// Requires at least 2 items AND a top-layer piece (top, dress, ethnic wear).
  /// A bottom-only or single-item result is never a complete outfit.
  static bool _isValidOutfit(List<ClothingItem> items) {
    if (items.length < 2) return false;

    // Check for tops
    final hasTop = items.any((item) => item.category.isTop);

    // Check for full body items (dress, jumpsuit) — these can stand alone as a layer
    final hasFullBody = items.any((item) => item.category.isFullBody);

    // Check for ethnic wear (can be standalone outfits)
    final hasEthnic = items.any((item) => item.category.isEthnic);

    // Valid if has top OR full body OR ethnic wear (and the count >= 2 check above passed)
    return hasTop || hasFullBody || hasEthnic;
  }
}
