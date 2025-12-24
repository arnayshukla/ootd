import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import '../models/outfit.dart';
import '../models/clothing_item.dart';
import '../services/database_service.dart';

class OutfitImageGenerator {
  /// Generate a shareable outfit image collage
  static Future<File?> generateOutfitImage(Outfit outfit) async {
    try {
      // Get all clothing items in the outfit
      final items = await _getOutfitItems(outfit);

      if (items.isEmpty) {
        return null;
      }

      // Create a canvas to draw the outfit
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // Define canvas size
      const double canvasWidth = 1080;
      const double canvasHeight = 1920;

      // Background
      final backgroundPaint = Paint()..color = const Color(0xFF1A1A2E);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, canvasWidth, canvasHeight),
        backgroundPaint,
      );

      //Header text
      final textPainter = TextPainter(
        text: const TextSpan(
          text: 'OOTD Outfit',
          style: TextStyle(
            color: Colors.white,
            fontSize: 48,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(canvas, const Offset(40, 60));

      // Occasion text
      final occasionPainter = TextPainter(
        text: TextSpan(
          text: outfit.occasion.label,
          style: const TextStyle(color: Color(0xFF8B5CF6), fontSize: 32),
        ),
        textDirection: TextDirection.ltr,
      );
      occasionPainter.layout();
      occasionPainter.paint(canvas, const Offset(40, 130));

      // Draw items in a grid layout
      double yOffset = 220;
      const double itemSpacing = 40;
      const double itemWidth = (canvasWidth - (3 * itemSpacing)) / 2;
      const double itemHeight = 450;

      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        final xOffset = (i % 2 == 0)
            ? itemSpacing
            : (itemSpacing * 2 + itemWidth);

        // Load and draw item image
        final file = File(item.imagePath);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final image = await decodeImageFromList(bytes);

          // Draw item image
          final srcRect = Rect.fromLTWH(
            0,
            0,
            image.width.toDouble(),
            image.height.toDouble(),
          );
          final dstRect = Rect.fromLTWH(
            xOffset,
            yOffset,
            itemWidth,
            itemHeight,
          );

          canvas.drawImageRect(
            image,
            srcRect,
            dstRect,
            Paint()..filterQuality = FilterQuality.high,
          );

          // Draw item label
          final labelPainter = TextPainter(
            text: TextSpan(
              text: item.category.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w600,
              ),
            ),
            textDirection: TextDirection.ltr,
          );
          labelPainter.layout();
          labelPainter.paint(
            canvas,
            Offset(xOffset + 16, yOffset + itemHeight - 50),
          );
        }

        // Move to next row after every 2 items
        if (i % 2 == 1) {
          yOffset += itemHeight + itemSpacing;
        }
      }

      // Footer text
      final footerPainter = TextPainter(
        text: const TextSpan(
          text: 'Created with OOTD App',
          style: TextStyle(color: Color(0xFF6B7280), fontSize: 20),
        ),
        textDirection: TextDirection.ltr,
      );
      footerPainter.layout();
      footerPainter.paint(canvas, const Offset(40, canvasHeight - 80));

      // Convert to image
      final picture = recorder.endRecording();
      final img = await picture.toImage(
        canvasWidth.toInt(),
        canvasHeight.toInt(),
      );

      // Convert to bytes
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      // Save to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/outfit_${outfit.id}.png');
      await file.writeAsBytes(pngBytes);

      return file;
    } catch (e) {
      debugPrint('Error generating outfit image: $e');
      return null;
    }
  }

  static Future<List<ClothingItem>> _getOutfitItems(Outfit outfit) async {
    final items = <ClothingItem>[];
    for (final itemId in outfit.itemIds) {
      final item = DatabaseService.getClothingItem(itemId);
      if (item != null) {
        items.add(item);
      }
    }
    return items;
  }
}
