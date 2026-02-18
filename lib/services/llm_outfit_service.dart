import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../models/clothing_item.dart';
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
      throw Exception('Need at least 2 items in wardrobe');
    }

    final wardrobeData = _buildWardrobeData(wardrobe);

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

    return _parseResponse(response, wardrobe);
  }

  static List<Map<String, dynamic>> _buildWardrobeData(
    List<ClothingItem> items,
  ) {
    final allOutfits = DatabaseService.getAllOutfits();

    return items.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;

      final outfitCount = allOutfits.where((o) => o.itemIds.contains(item.id)).length;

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
        'isFavorite': false, // TODO: Phase 3 -- use item.isFavorite once field is added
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

    print('LLM: Calling backend proxy at ${ApiConfig.backendUrl}...');

    final headers = await AuthService.authHeaders();

    final response = await http.post(
      Uri.parse('${ApiConfig.backendUrl}/api/outfits/generate'),
      headers: headers,
      body: jsonEncode(requestBody),
    );

    if (response.statusCode != 200) {
      print('Backend Error: ${response.body}');
      throw Exception('Backend API error: ${response.statusCode}');
    }

    final data = jsonDecode(response.body);

    if (data['success'] != true) {
      throw Exception('Backend returned error: ${data['error']}');
    }

    final outfitData = data['data'];
    final text = jsonEncode(outfitData);

    print('LLM: Received response from backend (${text.length} chars)');
    return text;
  }

  /// Parse LLM response and map to real items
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
        final reasoning = outfitJson['reasoning'] as String;

        // Map internal IDs to real items
        final items = <ClothingItem>[];
        print('LLM: Mapping item IDs: $itemIds');
        for (final itemId in itemIds) {
          try {
          final index = int.parse(itemId.replaceAll('item_', ''));
            print('LLM: Item ID $itemId -> index $index (wardrobe size: ${wardrobe.length})');
          if (index < wardrobe.length) {
            items.add(wardrobe[index]);
              print('LLM: Added item: ${wardrobe[index].category.label}');
            } else {
              print('LLM: Index $index out of bounds!');
            }
          } catch (e) {
            print('LLM: Error parsing item ID $itemId: $e');
          }
        }

        print('LLM: Outfit "$name" has ${items.length} items');
        if (items.length >= 2) {
          results.add({'name': name, 'items': items, 'reasoning': reasoning});
        } else {
          print('LLM: Skipping outfit - not enough items (need >= 2)');
        }
      }

      // Filter out invalid outfits before returning
      final validOutfits = results
          .where(
            (outfit) => _isValidOutfit(outfit['items'] as List<ClothingItem>),
          )
          .toList();

      print('LLM: Parsed ${validOutfits.length} valid outfits');
      return validOutfits;
    } catch (e) {
      print('LLM: Parse error: $e');
      print('Response was: $responseText');
      return [];
    }
  }

  /// Validate outfit completeness
  static bool _isValidOutfit(List<ClothingItem> items) {
    // Check for tops (using helper method)
    final hasTop = items.any((item) => item.category.isTop);

    // Check for full body items (dress, jumpsuit)
    final hasFullBody = items.any((item) => item.category.isFullBody);

    // Check for ethnic wear (can be standalone outfits)
    final hasEthnic = items.any((item) => item.category.isEthnic);

    // Valid if has top OR full body OR ethnic wear
    return hasTop || hasFullBody || hasEthnic;
  }
}
