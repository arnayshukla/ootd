import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../core/constants/app_constants.dart';
import '../models/clothing_item.dart';

/// Service for LLM-based outfit generation using Gemini AI
class LLMOutfitService {
  static const String _systemPrompt = '''
You are a professional fashion stylist. Create outfit recommendations using ONLY the provided wardrobe items.

Consider:
- Color harmony (complementary and analogous colors)
- Style consistency (don't mix formal with athletic)
- Occasion appropriateness  
- Weather and season
- Body type (BMI provided for fit suggestions)
- Fashion principles and current trends

Return JSON with this EXACT structure (no markdown, just JSON):
{
  "outfits": [
    {
      "name": "Outfit name",
      "item_ids": ["id1", "id2", "id3"],
      "reasoning": "Why this outfit works (2-3 sentences max)"
    }
  ]
}

Suggest 3 outfits. Use only the item IDs provided in the wardrobe list.
''';

  /// Generate outfits using Gemini AI
  static Future<List<Map<String, dynamic>>> generateOutfits({
    required String occasion,
    required List<ClothingItem> wardrobe,
    double? bmi,
    double? height, // Height in cm
    double? weight, // Weight in kg
    String? gender, // Add gender for better styling
    String? timeOfDay, // Add time of day for context
    List<String>? lockedCategories, // Categories that must be included in all outfits (multi-select)
  }) async {
    if (!ApiConfig.isConfigured) {
      throw Exception('Gemini API key not configured');
    }

    if (wardrobe.length < 3) {
      throw Exception('Need at least 3 items in wardrobe');
    }

    // Build wardrobe data with internal IDs
    final wardrobeData = _buildWardrobeData(wardrobe);

    // Build prompt
    final prompt = _buildPrompt(
      occasion,
      wardrobeData,
      bmi,
      height,
      weight,
      gender,
      timeOfDay,
    );

    // Call backend proxy if configured, otherwise call OpenAI directly
    String response;
    if (ApiConfig.useBackendProxy) {
      response = await _callBackendProxy(
        occasion,
        wardrobeData,
        bmi,
        height,
        weight,
        gender,
        timeOfDay,
        lockedCategories,
      );
    } else {
      response = await _callOpenAI(prompt);
    }

    // Parse and map response
    final outfits = _parseResponse(response, wardrobe);

    return outfits;
  }

  /// Build wardrobe data with internal IDs for LLM
  static List<Map<String, String>> _buildWardrobeData(
    List<ClothingItem> items,
  ) {
    return items.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;

      return {
        'id': 'item_$index',
        'type': item.category.label,
        'color': item.dominantColor ?? 'Unknown',
        'material': item.material?.label ?? 'Unknown',
        'style': item.style?.label ?? 'Casual',
        'fit': item.fit?.label ?? 'Regular',
        'notes': item.notes ?? '', // Add notes for AI consideration
        if (item.brand != null) 'brand': item.brand!,
      };
    }).toList();
  }

  /// Build the user prompt
  static String _buildPrompt(
    String occasion,
    List<Map<String, String>> wardrobe,
    double? bmi,
    double? height,
    double? weight,
    String? gender,
    String? timeOfDay,
  ) {
    final buffer = StringBuffer();

    buffer.writeln('Occasion: $occasion');
    if (height != null && weight != null) {
      buffer.writeln('User Height: ${height.toStringAsFixed(0)} cm');
      buffer.writeln('User Weight: ${weight.toStringAsFixed(1)} kg');
      buffer.writeln('Consider appropriate fits and proportions.');
    }
    if (bmi != null) {
      buffer.writeln('User BMI: ${bmi.toStringAsFixed(1)}');
    }
    if (gender != null) {
      print('LLM: Including gender in prompt: $gender');
      buffer.writeln('User Gender: $gender');
      buffer.writeln('Consider gender-appropriate styles and fits.');
    }
    if (timeOfDay != null) {
      print('LLM: Time of day: $timeOfDay');
      buffer.writeln('Time of Day: $timeOfDay');
      buffer.writeln('Consider time-appropriate outfit choices.');
    }
    buffer.writeln('\nAvailable wardrobe items:');

    for (final item in wardrobe) {
      buffer.writeln(
        '- ${item['id']}: ${item['type']} (${item['color']}, ${item['material']}, ${item['style']} style, ${item['fit']} fit)',
      );
    }

    buffer.writeln('\nSuggest 3 complete outfits using these items.');

    return buffer.toString();
  }

  /// Call OpenAI API
  static Future<String> _callOpenAI(String userPrompt) async {
    final requestBody = {
      'model': ApiConfig.openaiModel,
      'messages': [
        {'role': 'system', 'content': _systemPrompt},
        {'role': 'user', 'content': userPrompt},
      ],
      'temperature': 0.7,
      'max_tokens': 1024,
      'response_format': {'type': 'json_object'}, // Force JSON output
    };

    print('LLM: Calling OpenAI API...');

    final response = await http.post(
      Uri.parse(ApiConfig.openaiEndpoint),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${ApiConfig.openaiApiKey}',
      },
      body: jsonEncode(requestBody),
    );

    if (response.statusCode != 200) {
      print('LLM Error: ${response.body}');
      throw Exception('OpenAI API error: ${response.statusCode}');
    }

    final data = jsonDecode(response.body);
    final text = data['choices'][0]['message']['content'] as String;

    print('LLM: Received response (${text.length} chars)');
    return text;
  }

  /// Call backend proxy (Railway)
  static Future<String> _callBackendProxy(
    String occasion,
    List<Map<String, String>> wardrobe,
    double? bmi,
    double? height,
    double? weight,
    String? gender,
    String? timeOfDay,
    List<String>? lockedCategories,
  ) async {
    final requestBody = {
      'occasion': occasion,
      'wardrobe': wardrobe,
      if (bmi != null) 'bmi': bmi,
      if (height != null) 'height': height,
      if (weight != null) 'weight': weight,
      if (gender != null) 'gender': gender,
      if (timeOfDay != null) 'timeOfDay': timeOfDay,
      if (lockedCategories != null && lockedCategories.isNotEmpty) 'lockedCategories': lockedCategories,
    };

    print('LLM: Calling backend proxy at ${ApiConfig.backendUrl}...');
    if (lockedCategories != null && lockedCategories.isNotEmpty) {
      print('LLM: Locked categories: ${lockedCategories.join(', ')}');
    }
    if (height != null && weight != null) {
      print(
        'LLM: Including height/weight: ${height.toStringAsFixed(0)}cm, ${weight.toStringAsFixed(1)}kg',
      );
    }

    final response = await http.post(
      Uri.parse('${ApiConfig.backendUrl}/api/outfits/generate'),
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': ApiConfig.apiKey,
      },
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

    // Backend returns parsed JSON, convert back to string for consistency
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
