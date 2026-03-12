import '../core/utils/app_logger.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../models/clothing_item.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'analytics_service.dart';
import 'auth_service.dart';
import 'database_service.dart';

/// Service for AI trip packing list and outfit generation via backend proxy
class LLMTripService {
  static Future<Map<String, dynamic>> generateTripPacking({
    required String destination,
    required String occasion,
    required String startDate,
    required String endDate,
    required List<ClothingItem> wardrobe,
    double? bmi,
    double? height,
    double? weight,
    String? gender,
    int? age,
    String? customInstructions,
  }) async {
    if (!ApiConfig.isConfigured) {
      throw Exception('Backend not configured');
    }

    if (wardrobe.length < 2) {
      throw Exception(
        'Need at least 2 items in wardrobe to generate a trip packing list',
      );
    }

    final startDt = DateTime.tryParse(startDate) ?? DateTime.now();
    final endDt =
        DateTime.tryParse(endDate) ??
        DateTime.now().add(const Duration(days: 3));
    final durationDays = endDt.difference(startDt).inDays.abs() + 1;

    await AnalyticsService.trackTripPackingStarted(
      destination: destination,
      durationDays: durationDays,
    );
    final stopwatch = Stopwatch()..start();

    final wardrobeData = _buildWardrobeData(wardrobe);

    try {
      final response = await _callBackendProxy(
        destination,
        occasion,
        startDate,
        endDate,
        wardrobeData,
        bmi,
        height,
        weight,
        gender,
        age,
        customInstructions,
      );

      final result = _parseResponse(response, wardrobe);
      stopwatch.stop();

      await AnalyticsService.trackTripPackingSucceeded(
        destination: destination,
        durationDays: durationDays,
        itemsPacked: (result['packingList'] as List).length,
        outfitsGenerated: (result['outfits'] as List).length,
        durationMs: stopwatch.elapsedMilliseconds,
      );

      return result;
    } catch (e) {
      stopwatch.stop();
      await AnalyticsService.trackTripPackingFailed(
        destination: destination,
        reason: 'api_error_trip',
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
    String destination,
    String occasion,
    String startDate,
    String endDate,
    List<Map<String, dynamic>> wardrobe,
    double? bmi,
    double? height,
    double? weight,
    String? gender,
    int? age,
    String? customInstructions,
  ) async {
    final requestBody = {
      'destination': destination,
      'occasion': occasion,
      'startDate': startDate,
      'endDate': endDate,
      'wardrobe': wardrobe,
      if (bmi != null) 'bmi': bmi,
      if (height != null) 'height': height,
      if (weight != null) 'weight': weight,
      if (gender != null) 'gender': gender,
      if (age != null) 'age': age,
      if (customInstructions != null && customInstructions.trim().isNotEmpty)
        'customInstructions': customInstructions.trim(),
    };

    AppLogger.d('LLM: Calling trip pack API at ${ApiConfig.backendUrl}...');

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
      Uri.parse('${ApiConfig.backendUrl}/api/trips/pack'),
      headers: headers,
      body: jsonEncode(requestBody),
    );

    if (response.statusCode != 200) {
      AppLogger.w('Backend Error: ${response.body}');
      try {
        final errData = jsonDecode(response.body) as Map<String, dynamic>;
        final details = errData['details'] as List<dynamic>?;
        if (details != null && details.isNotEmpty) {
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

    final tripData =
        data['data']; // Expected to be the { packing_list: [], outfits: [], meta: {} } object
    final text = jsonEncode(tripData);

    AppLogger.d(
      'LLM: Received trip packing response from backend (${text.length} chars)',
    );
    return text;
  }

  /// Parses the LLM's structured JSON and maps internal 'item_X' IDs back to real ClothingItems.
  static Map<String, dynamic> _parseResponse(
    String responseText,
    List<ClothingItem> wardrobe,
  ) {
    try {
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

      final packingListJson = data['packing_list'] as List;
      final outfitsJson = data['outfits'] as List;

      // 1. Resolve Packing List
      final packingList = <ClothingItem>[];
      for (final itemId in packingListJson) {
        try {
          final index = int.parse((itemId as String).replaceAll('item_', ''));
          if (index < wardrobe.length) {
            packingList.add(wardrobe[index]);
          }
        } catch (e) {
          AppLogger.e('LLM: Error parsing packing list item ID $itemId: $e');
        }
      }

      // 2. Resolve Outfits
      final resolvedOutfits = <Map<String, dynamic>>[];
      for (final outfitJson in outfitsJson) {
        final itemIds = (outfitJson['item_ids'] as List).cast<String>();
        final name = outfitJson['name'] as String;

        // v2 structured reasoning for trips
        final reasoningData = outfitJson['reasoning'] as Map<String, dynamic>?;

        final items = <ClothingItem>[];
        for (final itemId in itemIds) {
          try {
            final index = int.parse(itemId.replaceAll('item_', ''));
            if (index < wardrobe.length) {
              items.add(wardrobe[index]);
            }
          } catch (e) {
            AppLogger.e('LLM: Error parsing outfit item ID $itemId: $e');
          }
        }

        if (items.length >= 2) {
          resolvedOutfits.add({
            'name': name,
            'items': items,
            'reasoningObj': reasoningData,
          });
        }
      }

      return {'packingList': packingList, 'outfits': resolvedOutfits};
    } catch (e) {
      AppLogger.e('LLM: Failed to parse trip response: $e');
      throw Exception('Failed to interpret AI response. Please try again.');
    }
  }
}
