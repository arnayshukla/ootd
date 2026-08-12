import '../core/utils/app_logger.dart';
import 'dart:io';
import 'package:image/image.dart' as img;

/// Service for extracting colors from images using on-device processing
class ColorService {
  /// Extract dominant colors from an image using k-means clustering simulation
  static Future<List<String>> extractColors(
    String imagePath, {
    int colorCount = 5,
  }) async {
    try {
      final file = File(imagePath);
      final bytes = await file.readAsBytes();
      final image = img.decodeImage(bytes);

      if (image == null) return [];

      // Resize image for faster processing
      final resized = img.copyResize(image, width: 100);

      // Sample pixels and count color frequencies
      final colorCounts = <int, int>{};

      for (int y = 0; y < resized.height; y++) {
        for (int x = 0; x < resized.width; x++) {
          final pixel = resized.getPixel(x, y);

          // Quantize colors to reduce unique values
          final r = (pixel.r.toInt() ~/ 32) * 32;
          final g = (pixel.g.toInt() ~/ 32) * 32;
          final b = (pixel.b.toInt() ~/ 32) * 32;

          // Skip very dark or very light colors (likely background)
          if (_isColorTooExtreme(r, g, b)) continue;

          final quantized = (r << 16) | (g << 8) | b;
          colorCounts[quantized] = (colorCounts[quantized] ?? 0) + 1;
        }
      }

      // Sort by frequency and take top colors
      final sortedColors = colorCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      // Filter out similar colors
      final uniqueColors = <String>[];
      for (final entry in sortedColors) {
        if (uniqueColors.length >= colorCount) break;

        final hex = _intToHex(entry.key);
        if (!_isSimilarToExisting(hex, uniqueColors)) {
          uniqueColors.add(hex);
        }
      }

      return uniqueColors;
    } catch (e) {
      AppLogger.e('Error extracting colors: $e');
      return [];
    }
  }

  /// Check if a color is too dark or too light
  static bool _isColorTooExtreme(int r, int g, int b) {
    final brightness = (r + g + b) / 3;
    return brightness < 30 || brightness > 225;
  }

  /// Convert integer color to hex string
  static String _intToHex(int color) {
    final r = (color >> 16) & 0xFF;
    final g = (color >> 8) & 0xFF;
    final b = color & 0xFF;
    return '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}';
  }

  /// Check if a color is too similar to existing colors
  static bool _isSimilarToExisting(String hex, List<String> existing) {
    final rgb1 = _hexToRgb(hex);

    for (final existingHex in existing) {
      final rgb2 = _hexToRgb(existingHex);
      final distance = _colorDistance(rgb1, rgb2);
      if (distance < 50) return true; // Threshold for similarity
    }

    return false;
  }

  /// Parse hex to RGB
  static List<int> _hexToRgb(String hex) {
    hex = hex.replaceFirst('#', '');
    return [
      int.parse(hex.substring(0, 2), radix: 16),
      int.parse(hex.substring(2, 4), radix: 16),
      int.parse(hex.substring(4, 6), radix: 16),
    ];
  }

  /// Calculate Euclidean distance between two colors
  static double _colorDistance(List<int> rgb1, List<int> rgb2) {
    final dr = rgb1[0] - rgb2[0];
    final dg = rgb1[1] - rgb2[1];
    final db = rgb1[2] - rgb2[2];
    return (dr * dr + dg * dg + db * db).toDouble();
  }

  /// Get a human-readable color name from hex
  static String getColorName(String hex) {
    final rgb = _hexToRgb(hex);
    final r = rgb[0];
    final g = rgb[1];
    final b = rgb[2];

    // Determine dominant channel and color name
    if (r > 200 && g > 200 && b > 200) return 'White';
    if (r < 50 && g < 50 && b < 50) return 'Black';
    if (r > 150 && g < 100 && b < 100) return 'Red';
    if (r < 100 && g > 150 && b < 100) return 'Green';
    if (r < 100 && g < 100 && b > 150) return 'Blue';
    if (r > 200 && g > 200 && b < 100) return 'Yellow';
    if (r > 200 && g < 150 && b > 150) return 'Pink';
    if (r > 150 && g > 100 && b < 100) return 'Orange';
    if (r > 100 && g < 100 && b > 100) return 'Purple';
    if (r > 100 && g > 100 && b > 100 && r < 200 && g < 200 && b < 200) {
      return 'Gray';
    }
    if (r > 100 && g > 50 && b < 50) return 'Brown';
    if (r < 100 && g > 100 && b > 100) return 'Teal';

    return 'Multi';
  }

  /// Returns a model-safe name and never throws for legacy or malformed data.
  static String safeColorName(String? value) {
    if (value == null || value.trim().isEmpty) return 'Unknown';
    final normalized = value.trim();
    if (!RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(normalized)) {
      return 'Unknown';
    }
    try {
      return getColorName(
        normalized.startsWith('#') ? normalized : '#$normalized',
      );
    } catch (_) {
      return 'Unknown';
    }
  }
}
