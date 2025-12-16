import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../core/constants/app_constants.dart';

/// Segmentation classes from selfie_multiclass model
enum SegmentClass {
  background(0, 'Background', Colors.transparent),
  hair(1, 'Hair', Colors.brown),
  bodySkin(2, 'Body/Skin', Color(0xFFFFDBB4)),
  face(3, 'Face', Color(0xFFFFCC99)),
  clothes(4, 'Clothes', Colors.blue),
  accessories(5, 'Accessories', Colors.purple);

  final int classIndex;
  final String label;
  final Color color;
  const SegmentClass(this.classIndex, this.label, this.color);
}

/// Detailed fashion categories from Fashion-MNIST classifier
enum FashionCategory {
  tshirtTop(0, 'T-shirt/top'),
  trouser(1, 'Trouser'),
  pullover(2, 'Pullover'),
  dress(3, 'Dress'),
  coat(4, 'Coat'),
  sandal(5, 'Sandal'),
  shirt(6, 'Shirt'),
  sneaker(7, 'Sneaker'),
  bag(8, 'Bag'),
  ankleBoot(9, 'Ankle boot');

  final int classIndex;
  final String label;
  const FashionCategory(this.classIndex, this.label);

  /// Map Fashion-MNIST category to app-level ClothingCategory
  ClothingCategory toAppCategory() {
    switch (this) {
      case FashionCategory.tshirtTop:
        return ClothingCategory.tshirt;
      case FashionCategory.shirt:
        return ClothingCategory.shirt;
      case FashionCategory.pullover:
        return ClothingCategory.sweater;
      case FashionCategory.trouser:
        return ClothingCategory.pants;
      case FashionCategory.dress:
        return ClothingCategory.dress;
      case FashionCategory.coat:
        return ClothingCategory.coat;
      case FashionCategory.sneaker:
        return ClothingCategory.sneakers;
      case FashionCategory.sandal:
        return ClothingCategory.sandals;
      case FashionCategory.ankleBoot:
        return ClothingCategory.boots;
      case FashionCategory.bag:
        return ClothingCategory.bag;
    }
  }
}

/// Result from clothing segmentation
class SegmentationResult {
  final Uint8List? clothesMask;
  final Uint8List? clothesImage;
  final List<SegmentedItem> items;
  final int width;
  final int height;

  SegmentationResult({
    this.clothesMask,
    this.clothesImage,
    this.items = const [],
    required this.width,
    required this.height,
  });
}

/// A segmented clothing item
class SegmentedItem {
  final String imagePath;
  final ClothingCategory suggestedCategory;
  final FashionCategory? detailedType; // NEW: Specific category from classifier
  final String? dominantColor;

  SegmentedItem({
    required this.imagePath,
    required this.suggestedCategory,
    this.detailedType,
    this.dominantColor,
  });
}

/// ML Service for on-device clothing segmentation using TFLite
class MlService {
  static Interpreter? _interpreter;
  static const String _modelPath = 'assets/models/selfie_multiclass.tflite';
  static const int _inputSize = 256;

  /// Initialize the TFLite interpreter
  static Future<bool> init() async {
    try {
      // Load model from assets
      _interpreter = await Interpreter.fromAsset(_modelPath);
      print('MlService: TFLite model loaded successfully');
      return true;
    } catch (e) {
      print('MlService: Failed to load TFLite model: $e');
      return false;
    }
  }

  /// Check if model is loaded
  static bool get isInitialized => _interpreter != null;

  // Fashion classifier model
  static Interpreter? _fashionClassifier;
  static const String _fashionModelPath =
      'assets/models/fashion_classifier.tflite';
  static const int _fashionInputSize = 28;

  /// Initialize fashion classifier model
  static Future<bool> initFashionClassifier() async {
    try {
      _fashionClassifier = await Interpreter.fromAsset(_fashionModelPath);
      print('MlService: Fashion classifier loaded successfully');
      return true;
    } catch (e) {
      print('MlService: Failed to load fashion classifier: $e');
      return false;
    }
  }

  /// Classify a segmented clothing item into detailed category
  static Future<FashionCategory?> classifyClothingItem(String imagePath) async {
    // DISABLED: Fashion classifier model has compatibility issues
    // Will be re-enabled after training compatible model
    return null;

    /* ORIGINAL CODE - DISABLED
    if (_fashionClassifier == null) {
      await initFashionClassifier();
      if (_fashionClassifier == null) return null;
    }

    try {
      // Load and preprocess image
      final imageFile = File(imagePath);
      if (!await imageFile.exists()) return null;

      final bytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);
      if (image == null) return null;

      // Convert to grayscale and resize to 28x28
      final grayscale = img.grayscale(image);
      final resized = img.copyResize(
        grayscale,
        width: _fashionInputSize,
        height: _fashionInputSize,
      );

      // Normalize pixel values to [0, 1] and prepare input tensor
      final input = List.generate(
        _fashionInputSize,
        (y) => List.generate(_fashionInputSize, (x) {
          final pixel = resized.getPixel(x, y);
          return pixel.r / 255.0; // Normalize to 0-1
        }),
      );

      // Prepare input tensor: [1, 28, 28, 1]
      final inputTensor = [
        input.map((row) => row.map((val) => [val]).toList()).toList(),
      ];

      // Prepare output tensor: [1, 10]
      final output = List.filled(1, List.filled(10, 0.0));

      // Run inference
      _fashionClassifier!.run(inputTensor, output);

      // Get predicted category
      final probabilities = output[0];
      int maxIndex = 0;
      double maxProb = probabilities[0];

      for (int i = 1; i < probabilities.length; i++) {
        if (probabilities[i] > maxProb) {
          maxProb = probabilities[i];
          maxIndex = i;
        }
      }

      // Only return if confidence is above threshold
      if (maxProb < 0.3) {
        print('FashionClassifier: Low confidence ($maxProb), skipping');
        return null;
      }

      print(
        'FashionClassifier: Predicted ${FashionCategory.values[maxIndex].label} (confidence: ${(maxProb * 100).toStringAsFixed(1)}%)',
      );
      return FashionCategory.values[maxIndex];
    } catch (e) {
      print('FashionClassifier: Error during classification: $e');
      return null;
    }
    */
  }

  /// Segment an image and extract the clothes region
  static Future<SegmentationResult?> segmentClothes(String imagePath) async {
    if (_interpreter == null) {
      final success = await init();
      if (!success) return null;
    }

    try {
      // Load and preprocess image
      final file = File(imagePath);
      final bytes = await file.readAsBytes();
      final originalImage = img.decodeImage(bytes);
      if (originalImage == null) return null;

      // Resize to model input size
      final resizedImage = img.copyResize(
        originalImage,
        width: _inputSize,
        height: _inputSize,
        interpolation: img.Interpolation.linear,
      );

      // Prepare input tensor [1, 256, 256, 3]
      final input = _imageToFloat32(resizedImage);

      // Prepare output tensor [1, 256, 256, 6] - 6 classes
      final output = List.generate(
        1,
        (_) => List.generate(
          _inputSize,
          (_) => List.generate(_inputSize, (_) => List.filled(6, 0.0)),
        ),
      );

      // Run inference
      _interpreter!.run(input, output);

      // Process output to get segmentation mask
      final mask = _processOutput(output[0]);

      // Extract clothes pixels
      final clothesMask = _createMask(mask, SegmentClass.clothes.classIndex);

      // Extract clothes from original image
      final clothesImage = await _extractMaskedRegion(
        originalImage,
        clothesMask,
        _inputSize,
        _inputSize,
      );

      // Save extracted clothes image
      final items = <SegmentedItem>[];
      if (clothesImage != null) {
        final savedPath = await _saveExtractedItem(clothesImage);
        if (savedPath != null) {
          items.add(
            SegmentedItem(
              imagePath: savedPath,
              suggestedCategory: _categorizeFromPosition(mask),
              dominantColor: await _extractDominantColor(clothesImage),
            ),
          );
        }
      }

      return SegmentationResult(
        clothesMask: clothesMask,
        clothesImage: clothesImage != null ? img.encodePng(clothesImage) : null,
        items: items,
        width: _inputSize,
        height: _inputSize,
      );
    } catch (e) {
      print('MlService: Segmentation error: $e');
      return null;
    }
  }

  /// Segment and extract multiple clothing items from a full-body photo
  static Future<List<SegmentedItem>> segmentFullBodyPhoto(
    String imagePath,
  ) async {
    if (_interpreter == null) {
      final success = await init();
      if (!success) return [];
    }

    try {
      final file = File(imagePath);
      final bytes = await file.readAsBytes();
      final originalImage = img.decodeImage(bytes);
      if (originalImage == null) return [];

      // Resize for processing
      final resizedImage = img.copyResize(
        originalImage,
        width: _inputSize,
        height: _inputSize,
        interpolation: img.Interpolation.linear,
      );

      // Run segmentation
      final input = _imageToFloat32(resizedImage);
      final output = List.generate(
        1,
        (_) => List.generate(
          _inputSize,
          (_) => List.generate(_inputSize, (_) => List.filled(6, 0.0)),
        ),
      );

      _interpreter!.run(input, output);
      final mask = _processOutput(output[0]);

      // DEBUG: Count pixels per class
      final classCounts = List.filled(6, 0);
      for (int y = 0; y < _inputSize; y++) {
        for (int x = 0; x < _inputSize; x++) {
          classCounts[mask[y][x]]++;
        }
      }
      print('MlService DEBUG: Class distribution:');
      for (int i = 0; i < 6; i++) {
        final percent = (classCounts[i] / (_inputSize * _inputSize) * 100)
            .toStringAsFixed(2);
        print(
          '  Class $i (${SegmentClass.values[i].label}): $classCounts[i] pixels ($percent%)',
        );
      }

      // Analyze the mask to find clothes regions
      final items = <SegmentedItem>[];

      // Extract clothes region
      final clothesMask = _createMask(mask, SegmentClass.clothes.classIndex);
      if (_hasMaskContent(clothesMask)) {
        // Split clothes into upper and lower based on vertical position
        final upperMask = _splitMaskVertically(clothesMask, true);
        final lowerMask = _splitMaskVertically(clothesMask, false);

        // Extract upper body clothing
        if (_hasMaskContent(upperMask)) {
          final upperImage = await _extractMaskedRegion(
            originalImage,
            upperMask,
            _inputSize,
            _inputSize,
          );
          if (upperImage != null) {
            final path = await _saveExtractedItem(upperImage);
            if (path != null) {
              // Classify the extracted item
              final fashionType = await classifyClothingItem(path);

              items.add(
                SegmentedItem(
                  imagePath: path,
                  suggestedCategory:
                      fashionType?.toAppCategory() ?? ClothingCategory.tshirt,
                  detailedType: fashionType,
                  dominantColor: await _extractDominantColor(upperImage),
                ),
              );
            }
          }
        }

        // Extract lower body clothing
        if (_hasMaskContent(lowerMask)) {
          final lowerImage = await _extractMaskedRegion(
            originalImage,
            lowerMask,
            _inputSize,
            _inputSize,
          );
          if (lowerImage != null) {
            final path = await _saveExtractedItem(lowerImage);
            if (path != null) {
              // Classify the extracted item
              final fashionType = await classifyClothingItem(path);

              items.add(
                SegmentedItem(
                  imagePath: path,
                  suggestedCategory:
                      fashionType?.toAppCategory() ?? ClothingCategory.pants,
                  detailedType: fashionType,
                  dominantColor: await _extractDominantColor(lowerImage),
                ),
              );
            }
          }
        }
      }

      // Extract accessories if present
      final accessoriesMask = _createMask(
        mask,
        SegmentClass.accessories.classIndex,
      );
      if (_hasMaskContent(accessoriesMask)) {
        final accessoriesImage = await _extractMaskedRegion(
          originalImage,
          accessoriesMask,
          _inputSize,
          _inputSize,
        );
        if (accessoriesImage != null) {
          final path = await _saveExtractedItem(accessoriesImage);
          if (path != null) {
            // Classify the extracted item
            final fashionType = await classifyClothingItem(path);

            items.add(
              SegmentedItem(
                imagePath: path,
                suggestedCategory:
                    fashionType?.toAppCategory() ?? ClothingCategory.bag,
                detailedType: fashionType,
                dominantColor: await _extractDominantColor(accessoriesImage),
              ),
            );
          }
        }
      }

      return items;
    } catch (e) {
      print('MlService: Full body segmentation error: $e');
      return [];
    }
  }

  /// Convert image to Float32 input tensor [1, 256, 256, 3]
  static List<List<List<List<double>>>> _imageToFloat32(img.Image image) {
    final result = List.generate(
      1,
      (_) => List.generate(
        _inputSize,
        (y) => List.generate(_inputSize, (x) {
          final pixel = image.getPixel(x, y);
          return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
        }),
      ),
    );
    return result;
  }

  /// Process model output to get class indices
  static List<List<int>> _processOutput(List<List<List<double>>> output) {
    final mask = List.generate(_inputSize, (y) {
      return List.generate(_inputSize, (x) {
        // Find class with highest probability
        int maxClass = 0;
        double maxProb = output[y][x][0];
        for (int c = 1; c < 6; c++) {
          if (output[y][x][c] > maxProb) {
            maxProb = output[y][x][c];
            maxClass = c;
          }
        }
        return maxClass;
      });
    });
    return mask;
  }

  /// Create binary mask for a specific class
  static Uint8List _createMask(
    List<List<int>> segmentationMask,
    int targetClass,
  ) {
    final mask = Uint8List(_inputSize * _inputSize);
    for (int y = 0; y < _inputSize; y++) {
      for (int x = 0; x < _inputSize; x++) {
        mask[y * _inputSize + x] = segmentationMask[y][x] == targetClass
            ? 255
            : 0;
      }
    }
    return mask;
  }

  /// Check if mask has any content
  static bool _hasMaskContent(Uint8List mask) {
    int count = 0;
    for (final pixel in mask) {
      if (pixel > 0) count++;
    }
    final percent = (count / (_inputSize * _inputSize) * 100);
    print('MlService: Mask has $count pixels (${percent.toStringAsFixed(2)}%)');
    // Lower threshold to 0.1% to catch smaller items
    return count > (_inputSize * _inputSize * 0.001);
  }

  /// Split mask into upper or lower half
  static Uint8List _splitMaskVertically(Uint8List mask, bool upper) {
    final result = Uint8List(_inputSize * _inputSize);
    final midY = _inputSize ~/ 2;

    for (int y = 0; y < _inputSize; y++) {
      for (int x = 0; x < _inputSize; x++) {
        final idx = y * _inputSize + x;
        if (upper && y < midY) {
          result[idx] = mask[idx];
        } else if (!upper && y >= midY) {
          result[idx] = mask[idx];
        }
      }
    }
    return result;
  }

  /// Extract masked region from original image
  static Future<img.Image?> _extractMaskedRegion(
    img.Image original,
    Uint8List mask,
    int maskWidth,
    int maskHeight,
  ) async {
    try {
      // Scale mask to original image size
      final scaleX = original.width / maskWidth;
      final scaleY = original.height / maskHeight;

      // Find bounding box of masked region
      int minX = maskWidth, maxX = 0, minY = maskHeight, maxY = 0;
      for (int y = 0; y < maskHeight; y++) {
        for (int x = 0; x < maskWidth; x++) {
          if (mask[y * maskWidth + x] > 0) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }

      if (minX >= maxX || minY >= maxY) return null;

      // Add padding
      final padding = 10;
      minX = (minX - padding).clamp(0, maskWidth - 1);
      maxX = (maxX + padding).clamp(0, maskWidth - 1);
      minY = (minY - padding).clamp(0, maskHeight - 1);
      maxY = (maxY + padding).clamp(0, maskHeight - 1);

      // Map to original image coordinates
      final origMinX = (minX * scaleX).round().clamp(0, original.width - 1);
      final origMaxX = (maxX * scaleX).round().clamp(0, original.width - 1);
      final origMinY = (minY * scaleY).round().clamp(0, original.height - 1);
      final origMaxY = (maxY * scaleY).round().clamp(0, original.height - 1);

      // Crop the region
      final cropped = img.copyCrop(
        original,
        x: origMinX,
        y: origMinY,
        width: origMaxX - origMinX,
        height: origMaxY - origMinY,
      );

      return cropped;
    } catch (e) {
      print('MlService: Failed to extract masked region: $e');
      return null;
    }
  }

  /// Save extracted item to documents directory
  static Future<String?> _saveExtractedItem(img.Image image) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final segmentedDir = Directory('${appDir.path}/segmented');
      if (!await segmentedDir.exists()) {
        await segmentedDir.create(recursive: true);
      }

      final fileName = 'seg_${DateTime.now().millisecondsSinceEpoch}.png';
      final filePath = '${segmentedDir.path}/$fileName';

      final bytes = img.encodePng(image);
      await File(filePath).writeAsBytes(bytes);

      return filePath;
    } catch (e) {
      print('MlService: Failed to save extracted item: $e');
      return null;
    }
  }

  /// Extract dominant color from image
  static Future<String?> _extractDominantColor(img.Image image) async {
    try {
      // Sample pixels and find dominant color
      final colorCounts = <int, int>{};

      for (int y = 0; y < image.height; y += 4) {
        for (int x = 0; x < image.width; x += 4) {
          final pixel = image.getPixel(x, y);
          if (pixel.a < 128) continue; // Skip transparent pixels

          // Quantize
          final r = (pixel.r.toInt() ~/ 32) * 32;
          final g = (pixel.g.toInt() ~/ 32) * 32;
          final b = (pixel.b.toInt() ~/ 32) * 32;

          if (r < 30 && g < 30 && b < 30) continue; // Skip black
          if (r > 225 && g > 225 && b > 225) continue; // Skip white

          final key = (r << 16) | (g << 8) | b;
          colorCounts[key] = (colorCounts[key] ?? 0) + 1;
        }
      }

      if (colorCounts.isEmpty) return null;

      // Find most common color
      final sorted = colorCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final dominant = sorted.first.key;
      final r = (dominant >> 16) & 0xFF;
      final g = (dominant >> 8) & 0xFF;
      final b = dominant & 0xFF;

      return '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}';
    } catch (e) {
      return null;
    }
  }

  /// Categorize clothing based on vertical position in mask
  static ClothingCategory _categorizeFromPosition(List<List<int>> mask) {
    // Find average Y position of clothes pixels
    int totalY = 0;
    int count = 0;

    for (int y = 0; y < _inputSize; y++) {
      for (int x = 0; x < _inputSize; x++) {
        if (mask[y][x] == SegmentClass.clothes.classIndex) {
          totalY += y;
          count++;
        }
      }
    }

    if (count == 0) return ClothingCategory.tshirt;

    final avgY = totalY / count;
    final relativeY = avgY / _inputSize;

    // Top portion of image = upper body clothing
    if (relativeY < 0.4) return ClothingCategory.tshirt;
    // Middle = could be dress
    if (relativeY < 0.6) return ClothingCategory.dress;
    // Lower = bottoms
    return ClothingCategory.jeans;
  }

  /// Clean up resources
  static void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}
