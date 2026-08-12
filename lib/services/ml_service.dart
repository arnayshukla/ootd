import '../core/utils/app_logger.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../core/constants/app_constants.dart';

/// Segmentation classes from fashion_segmentation model V2 (13 granular classes)
enum SegmentClass {
  background(0, 'Background', Colors.transparent),
  skin(1, 'Skin', Color(0xFFFFDBB4)),
  hair(2, 'Hair', Colors.brown),
  upperClothes(3, 'Upper Clothes', Colors.blue),
  pants(4, 'Pants', Color(0xFF006400)),
  skirt(5, 'Skirt', Color(0xFFFF69B4)),
  dress(6, 'Dress', Color(0xFFFF0080)),
  shoes(7, 'Shoes', Colors.orange),
  hat(8, 'Hat', Colors.yellow),
  sunglasses(9, 'Sunglasses', Colors.cyan),
  bag(10, 'Bag', Colors.purple),
  belt(11, 'Belt', Color(0xFF8B5A2B)),
  scarf(12, 'Scarf', Colors.lime);

  final int classIndex;
  final String label;
  final Color color;
  const SegmentClass(this.classIndex, this.label, this.color);
}

/// Detailed fashion categories from custom classifier (27 classes)
enum FashionCategory {
  belt(0, 'Belt'),
  blazer(1, 'Blazer'),
  cap(2, 'Cap'),
  casualShoes(3, 'Casual Shoes'),
  dress(4, 'Dress'),
  flipFlops(5, 'Flip Flops'),
  formalShoes(6, 'Formal Shoes'),
  handbag(7, 'Handbag'),
  heels(8, 'Heels'),
  jacket(9, 'Jacket'),
  jeans(10, 'Jeans'),
  jumpsuit(11, 'Jumpsuit'),
  kurta(12, 'Kurta'),
  leggings(13, 'Leggings'),
  sandals(14, 'Sandals'),
  shirt(15, 'Shirt'),
  shorts(16, 'Shorts'),
  skirt(17, 'Skirt'),
  sportsShoes(18, 'Sports Shoes'),
  sunglasses(19, 'Sunglasses'),
  sweater(20, 'Sweater'),
  sweatshirt(21, 'Sweatshirt'),
  top(22, 'Top'),
  trackPants(23, 'Track Pants'),
  trousers(24, 'Trousers'),
  tshirt(25, 'T-shirt'),
  watch(26, 'Watch');

  final int classIndex;
  final String label;
  const FashionCategory(this.classIndex, this.label);

  /// Map fashion category to app-level ClothingCategory (1:1 mapping)
  ClothingCategory toAppCategory() {
    switch (this) {
      // Tops
      case FashionCategory.tshirt:
        return ClothingCategory.tshirt;
      case FashionCategory.shirt:
        return ClothingCategory.shirt;
      case FashionCategory.top:
        return ClothingCategory.top;
      case FashionCategory.sweater:
        return ClothingCategory.sweater;
      case FashionCategory.sweatshirt:
        return ClothingCategory.sweatshirt;
      case FashionCategory.kurta:
        return ClothingCategory.kurta;

      // Outerwear
      case FashionCategory.jacket:
        return ClothingCategory.jacket;
      case FashionCategory.blazer:
        return ClothingCategory.blazer;

      // Bottoms
      case FashionCategory.jeans:
        return ClothingCategory.jeans;
      case FashionCategory.trousers:
        return ClothingCategory.trousers;
      case FashionCategory.trackPants:
        return ClothingCategory.joggers;
      case FashionCategory.shorts:
        return ClothingCategory.shorts;
      case FashionCategory.skirt:
        return ClothingCategory.skirt;
      case FashionCategory.leggings:
        return ClothingCategory.leggings;

      // Full body
      case FashionCategory.dress:
        return ClothingCategory.dress;
      case FashionCategory.jumpsuit:
        return ClothingCategory.jumpsuit;

      // Footwear
      case FashionCategory.casualShoes:
        return ClothingCategory.shoes;
      case FashionCategory.sportsShoes:
        return ClothingCategory.sneakers;
      case FashionCategory.formalShoes:
        return ClothingCategory.formalShoes;
      case FashionCategory.sandals:
        return ClothingCategory.sandals;
      case FashionCategory.flipFlops:
        return ClothingCategory.flipFlops;
      case FashionCategory.heels:
        return ClothingCategory.heels;

      // Accessories
      case FashionCategory.handbag:
        return ClothingCategory.bag;
      case FashionCategory.belt:
        return ClothingCategory.belt;
      case FashionCategory.cap:
        return ClothingCategory.hat;
      case FashionCategory.sunglasses:
        return ClothingCategory.sunglasses;
      case FashionCategory.watch:
        return ClothingCategory.watch;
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
  final FashionCategory? detailedType;
  final String? dominantColor;

  SegmentedItem({
    required this.imagePath,
    required this.suggestedCategory,
    this.detailedType,
    this.dominantColor,
  });
}

class FashionPrediction {
  final FashionCategory category;
  final double confidence;

  const FashionPrediction({required this.category, required this.confidence});
}

class FashionClassificationResult {
  final FashionCategory category;
  final double confidence;
  final List<FashionPrediction> alternatives;

  const FashionClassificationResult({
    required this.category,
    required this.confidence,
    this.alternatives = const [],
  });
}

/// Helper class for bounding box coordinates
class _BoundingBox {
  final int maskMinX, maskMaxX, maskMinY, maskMaxY;
  final int origMinX, origMaxX, origMinY, origMaxY;
  final double scaleX, scaleY;

  _BoundingBox({
    required this.maskMinX,
    required this.maskMaxX,
    required this.maskMinY,
    required this.maskMaxY,
    required this.origMinX,
    required this.origMaxX,
    required this.origMinY,
    required this.origMaxY,
    required this.scaleX,
    required this.scaleY,
  });
}

enum _ModelLoadStrategy { buffer, file }

/// ML Service for on-device clothing segmentation and classification using TFLite
class MlService {
  // Keep model bytes alive when using Interpreter.fromBuffer so Dart GC cannot
  // reclaim the underlying memory while the native TFLite runtime is still
  // reading from it during release-mode inference.
  static Uint8List? _segmentationModelBuffer;
  static Uint8List? _classifierModelBuffer;

  // Segmentation model
  static Interpreter? _segmentationInterpreter;
  static const String _segmentationModelPath =
      'assets/models/fashion_segmentation.tflite';
  static const int _segmentationInputSize = 256;
  static const int _segmentationNumClasses = 13;
  // On iOS, prefer file-based loading: the model is copied to Application
  // Support and loaded via mmap from an unencrypted path, avoiding any
  // FairPlay / buffer lifecycle issues in App Store builds.
  static _ModelLoadStrategy _segmentationLoadStrategy = Platform.isIOS
      ? _ModelLoadStrategy.file
      : _ModelLoadStrategy.buffer;

  // Classifier model
  static Interpreter? _classifierInterpreter;
  static const String _classifierModelPath =
      'assets/models/fashion_classifier.tflite';
  static const int _classifierInputSize = 224;
  static const int _classifierNumClasses = 27;
  static _ModelLoadStrategy _classifierLoadStrategy = Platform.isIOS
      ? _ModelLoadStrategy.file
      : _ModelLoadStrategy.buffer;

  /// Load the model bytes directly from the asset bundle.
  ///
  /// This avoids asset mmap() behavior from `Interpreter.fromAsset`, which has
  /// historically been fragile in App Store builds.
  static Future<Uint8List> _loadModelBytes(String assetPath) async {
    final asset = await rootBundle.load(assetPath);
    // IMPORTANT: Use offsetInBytes + lengthInBytes to get exactly the asset
    // data. ByteData can be a VIEW into a larger ByteBuffer; plain
    // buffer.asUint8List() would include bytes outside the asset, silently
    // corrupting the model in release builds.
    return asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
  }

  /// Copy the bundled model to Application Support and always overwrite it.
  ///
  /// Overwriting avoids stale/corrupt cached copies surviving across App Store
  /// updates, which is especially important while we are iterating on release
  /// fixes for iOS.
  static Future<String> _copyModelToSupport(String assetPath) async {
    // We use getApplicationSupportDirectory() instead of Documents directory
    // so Apple doesn't reject the app for backing up 50MB models to iCloud!
    final supportDir = await getApplicationSupportDirectory();
    await supportDir.create(recursive: true);
    final fileName = assetPath.split('/').last;
    final file = File('${supportDir.path}/$fileName');
    final bytes = await _loadModelBytes(assetPath);

    AppLogger.d('MlService: Refreshing $fileName in Application Support...');
    await file.writeAsBytes(bytes, flush: true);

    final writtenLength = await file.length();
    if (writtenLength != bytes.lengthInBytes) {
      throw StateError(
        'Model copy length mismatch for $fileName '
        '(expected ${bytes.lengthInBytes}, got $writtenLength)',
      );
    }

    return file.path;
  }

  static Future<void> _disposeSegmentationInterpreter() async {
    _segmentationInterpreter?.close();
    _segmentationInterpreter = null;
  }

  static Future<void> _disposeClassifierInterpreter() async {
    _classifierInterpreter?.close();
    _classifierInterpreter = null;
  }

  static Future<void> _loadSegmentationWithStrategy(
    _ModelLoadStrategy strategy,
  ) async {
    await _disposeSegmentationInterpreter();

    switch (strategy) {
      case _ModelLoadStrategy.buffer:
        _segmentationModelBuffer = await _loadModelBytes(
          _segmentationModelPath,
        );
        _segmentationInterpreter = Interpreter.fromBuffer(
          _segmentationModelBuffer!,
        );
        break;
      case _ModelLoadStrategy.file:
        _segmentationModelBuffer = null;
        final safePath = await _copyModelToSupport(_segmentationModelPath);
        _segmentationInterpreter = Interpreter.fromFile(File(safePath));
        break;
    }
  }

  static Future<void> _loadClassifierWithStrategy(
    _ModelLoadStrategy strategy,
  ) async {
    await _disposeClassifierInterpreter();

    switch (strategy) {
      case _ModelLoadStrategy.buffer:
        _classifierModelBuffer = await _loadModelBytes(_classifierModelPath);
        _classifierInterpreter = Interpreter.fromBuffer(
          _classifierModelBuffer!,
        );
        break;
      case _ModelLoadStrategy.file:
        _classifierModelBuffer = null;
        final safePath = await _copyModelToSupport(_classifierModelPath);
        _classifierInterpreter = Interpreter.fromFile(File(safePath));
        break;
    }
  }

  static List<_ModelLoadStrategy> _attemptOrder(_ModelLoadStrategy preferred) =>
      preferred == _ModelLoadStrategy.buffer
      ? const [_ModelLoadStrategy.buffer, _ModelLoadStrategy.file]
      : const [_ModelLoadStrategy.file, _ModelLoadStrategy.buffer];

  static Future<bool> _initSegmentation({
    bool forceReload = false,
    _ModelLoadStrategy? preferredStrategy,
  }) async {
    if (_segmentationInterpreter != null && !forceReload) return true;

    final preferred = preferredStrategy ?? _segmentationLoadStrategy;
    for (final strategy in _attemptOrder(preferred)) {
      try {
        await _loadSegmentationWithStrategy(strategy);
        _segmentationLoadStrategy = strategy;
        AppLogger.d(
          'MlService: Segmentation model loaded successfully via ${strategy.name}',
        );
        return true;
      } catch (e, st) {
        AppLogger.w(
          'MlService: Failed to load segmentation model via ${strategy.name}',
          error: e,
          stackTrace: st,
        );
      }
    }
    return false;
  }

  /// Initialize the segmentation model
  static Future<bool> init({bool forceReload = false}) async {
    return _initSegmentation(forceReload: forceReload);
  }

  /// Check if segmentation model is loaded
  static bool get isInitialized => _segmentationInterpreter != null;

  static Future<bool> _initFashionClassifier({
    bool forceReload = false,
    _ModelLoadStrategy? preferredStrategy,
  }) async {
    if (_classifierInterpreter != null && !forceReload) return true;

    final preferred = preferredStrategy ?? _classifierLoadStrategy;
    for (final strategy in _attemptOrder(preferred)) {
      try {
        await _loadClassifierWithStrategy(strategy);
        _classifierLoadStrategy = strategy;
        AppLogger.d(
          'MlService: Fashion classifier loaded successfully via ${strategy.name}',
        );
        return true;
      } catch (e, st) {
        AppLogger.w(
          'MlService: Failed to load fashion classifier via ${strategy.name}',
          error: e,
          stackTrace: st,
        );
      }
    }
    return false;
  }

  /// Initialize fashion classifier model
  static Future<bool> initFashionClassifier({bool forceReload = false}) async {
    return _initFashionClassifier(forceReload: forceReload);
  }

  /// Classify a segmented clothing item into detailed category
  static Future<FashionCategory?> classifyClothingItem(String imagePath) async {
    final result = await classifyClothingItemDetailed(imagePath);
    return result?.category;
  }

  static Future<FashionClassificationResult?> classifyClothingItemDetailed(
    String imagePath,
  ) async {
    if (_classifierInterpreter == null) {
      await initFashionClassifier();
      if (_classifierInterpreter == null) return null;
    }

    try {
      // Load and preprocess image
      final imageFile = File(imagePath);
      if (!await imageFile.exists()) return null;

      final bytes = await imageFile.readAsBytes();
      img.Image? image = img.decodeImage(bytes);
      if (image == null) return null;

      // Resize to 224x224 (classifier input size)
      final resized = img.copyResize(
        image,
        width: _classifierInputSize,
        height: _classifierInputSize,
        interpolation: img.Interpolation.linear,
      );

      // Prepare input tensor [1, 224, 224, 3] - RGB normalized to [0, 1]
      final input = List.generate(
        1,
        (_) => List.generate(
          _classifierInputSize,
          (y) => List.generate(_classifierInputSize, (x) {
            final pixel = resized.getPixel(x, y);
            return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
          }),
        ),
      );

      // Prepare output tensor [1, 27]
      final output = List.filled(1, List.filled(_classifierNumClasses, 0.0));

      // Run inference
      _classifierInterpreter!.run(input, output);

      // Get predicted category with top 3 for debugging
      final probabilities = output[0];

      // Create sorted list of (index, probability) pairs
      final indexed = List.generate(
        probabilities.length,
        (i) => (i, probabilities[i]),
      );
      indexed.sort((a, b) => b.$2.compareTo(a.$2));

      // Debug: Show top 3 predictions
      AppLogger.d('FashionClassifier: Top predictions:');
      for (int i = 0; i < 3 && i < indexed.length; i++) {
        final idx = indexed[i].$1;
        final prob = indexed[i].$2;
        final catName = idx < FashionCategory.values.length
            ? FashionCategory.values[idx].label
            : 'Unknown';
        AppLogger.d(
          '  ${i + 1}. $catName: ${(prob * 100).toStringAsFixed(1)}%',
        );
      }

      final maxIndex = indexed[0].$1;
      final maxProb = indexed[0].$2;

      // Only return if confidence is above threshold (50% = meaningful prediction)
      // Below this, the model is essentially guessing
      if (maxProb < 0.5) {
        AppLogger.d(
          'FashionClassifier: Low confidence (${(maxProb * 100).toStringAsFixed(1)}%), using fallback',
        );
        return null;
      }

      final category = FashionCategory.values[maxIndex];
      AppLogger.d(
        'FashionClassifier: ✓ Predicted ${category.label} (confidence: ${(maxProb * 100).toStringAsFixed(1)}%)',
      );
      final alternatives = indexed
          .take(3)
          .where((entry) => entry.$1 < FashionCategory.values.length)
          .map(
            (entry) => FashionPrediction(
              category: FashionCategory.values[entry.$1],
              confidence: entry.$2,
            ),
          )
          .toList(growable: false);
      return FashionClassificationResult(
        category: category,
        confidence: maxProb,
        alternatives: alternatives,
      );
    } catch (e) {
      AppLogger.e('FashionClassifier: Error during classification: $e');
      return null;
    }
  }

  /// Internal helper to classify upper_clothes with sanity check
  /// Checks ALL predictions (sorted by confidence) and returns first valid top type
  static Future<ClothingCategory?> _classifyUpperClothes(
    img.Image cleanCrop,
  ) async {
    final allPredictions = await _classifyInMemoryImageAllPredictions(
      cleanCrop,
    );
    if (allPredictions == null || allPredictions.isEmpty) return null;

    // Valid top types
    final validTopTypes = [
      FashionCategory.tshirt,
      FashionCategory.shirt,
      FashionCategory.top,
      FashionCategory.sweater,
      FashionCategory.sweatshirt,
      FashionCategory.blazer,
      FashionCategory.jacket,
      FashionCategory.kurta,
    ];

    // Check predictions in order of confidence (filtered for > 0)
    for (final (category, confidence) in allPredictions) {
      if (validTopTypes.contains(category)) {
        AppLogger.d(
          'MlService: Classifier → ${category.label} (${(confidence * 100).toStringAsFixed(1)}%)',
        );
        return category.toAppCategory();
      } else {
        AppLogger.d(
          'MlService: Skipping invalid: ${category.label} (${(confidence * 100).toStringAsFixed(1)}%)',
        );
      }
    }

    // No valid predictions found
    AppLogger.d('MlService: No valid top types found, using fallback');
    return null;
  }

  /// Get ALL classifier predictions sorted by confidence (non-zero only)
  static Future<List<(FashionCategory, double)>?>
  _classifyInMemoryImageAllPredictions(img.Image image) async {
    if (_classifierInterpreter == null) {
      await initFashionClassifier();
      if (_classifierInterpreter == null) return null;
    }

    try {
      final resized = img.copyResize(
        image,
        width: _classifierInputSize,
        height: _classifierInputSize,
        interpolation: img.Interpolation.linear,
      );

      final input = List.generate(
        1,
        (_) => List.generate(
          _classifierInputSize,
          (y) => List.generate(_classifierInputSize, (x) {
            final pixel = resized.getPixel(x, y);
            return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
          }),
        ),
      );

      final output = List.filled(1, List.filled(_classifierNumClasses, 0.0));
      _classifierInterpreter!.run(input, output);

      final probabilities = output[0];

      // Create list of (category, confidence) for non-zero predictions
      final predictions = <(FashionCategory, double)>[];
      for (
        int i = 0;
        i < probabilities.length && i < FashionCategory.values.length;
        i++
      ) {
        if (probabilities[i] > 0.0) {
          // Only non-zero
          predictions.add((FashionCategory.values[i], probabilities[i]));
        }
      }

      // Sort by confidence descending
      predictions.sort((a, b) => b.$2.compareTo(a.$2));
      return predictions;
    } catch (e) {
      AppLogger.e('FashionClassifier: Error: $e');
      return null;
    }
  }

  // NOTE: Classifier enabled with sanity check for upper_clothes only

  /// Classify an in-memory image (for masked classifier images)
  /// Kept for potential future use — currently classification uses _classifyUpperClothes.
  // ignore: unused_element
  static Future<FashionCategory?> _classifyInMemoryImage(
    img.Image image,
  ) async {
    if (_classifierInterpreter == null) {
      await initFashionClassifier();
      if (_classifierInterpreter == null) return null;
    }

    try {
      // Resize to 224x224 (classifier input size)
      final resized = img.copyResize(
        image,
        width: _classifierInputSize,
        height: _classifierInputSize,
        interpolation: img.Interpolation.linear,
      );

      // Prepare input tensor [1, 224, 224, 3] - RGB normalized to [0, 1]
      final input = List.generate(
        1,
        (_) => List.generate(
          _classifierInputSize,
          (y) => List.generate(_classifierInputSize, (x) {
            final pixel = resized.getPixel(x, y);
            return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
          }),
        ),
      );

      // Prepare output tensor [1, 27]
      final output = List.filled(1, List.filled(_classifierNumClasses, 0.0));

      // Run inference
      _classifierInterpreter!.run(input, output);

      // Get predicted category with top 3 for debugging
      final probabilities = output[0];

      // Create sorted list of (index, probability) pairs
      final indexed = List.generate(
        probabilities.length,
        (i) => (i, probabilities[i]),
      );
      indexed.sort((a, b) => b.$2.compareTo(a.$2));

      final maxIndex = indexed[0].$1;
      final maxProb = indexed[0].$2;

      if (maxProb < 0.5) {
        AppLogger.d(
          'FashionClassifier: Low confidence (${(maxProb * 100).toStringAsFixed(1)}%), using fallback',
        );
        return null;
      }

      final category = FashionCategory.values[maxIndex];
      AppLogger.d(
        'FashionClassifier: ✓ Predicted ${category.label} (confidence: ${(maxProb * 100).toStringAsFixed(1)}%)',
      );
      return category;
    } catch (e) {
      AppLogger.e(
        'FashionClassifier: Error during in-memory classification: $e',
      );
      return null;
    }
  }

  /// Segment an image and extract the clothes region
  static Future<SegmentationResult?> segmentClothes(String imagePath) async {
    if (_segmentationInterpreter == null) {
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
        width: _segmentationInputSize,
        height: _segmentationInputSize,
        interpolation: img.Interpolation.linear,
      );

      // Prepare input tensor [1, 256, 256, 3]
      final input = _imageToFloat32(resizedImage);

      // Prepare output tensor [1, 256, 256, 13] - 13 classes
      final output = List.generate(
        1,
        (_) => List.generate(
          _segmentationInputSize,
          (_) => List.generate(
            _segmentationInputSize,
            (_) => List.filled(_segmentationNumClasses, 0.0),
          ),
        ),
      );

      // Run inference
      _segmentationInterpreter!.run(input, output);

      // Process output to get segmentation mask
      final mask = _processOutput(output[0]);

      // Extract upper body clothes pixels
      final upperBodyMask = _createMask(
        mask,
        SegmentClass.upperClothes.classIndex,
      );

      // Extract clothes from original image
      final clothesImage = await _extractMaskedRegion(
        originalImage,
        upperBodyMask,
        _segmentationInputSize,
        _segmentationInputSize,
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
        clothesMask: upperBodyMask,
        clothesImage: clothesImage != null ? img.encodePng(clothesImage) : null,
        items: items,
        width: _segmentationInputSize,
        height: _segmentationInputSize,
      );
    } catch (e) {
      AppLogger.e('MlService: Segmentation error: $e');
      return null;
    }
  }

  /// Segment and extract multiple clothing items from a full-body photo
  static Future<List<SegmentedItem>> segmentFullBodyPhoto(
    String imagePath,
  ) async {
    if (_segmentationInterpreter == null) {
      final success = await init();
      if (!success) return [];
    }

    try {
      var items = await _segmentFullBodyPhotoOnce(imagePath);

      // P0 hardening: App Store builds have shown "empty mask" / "no items"
      // behavior depending on how the model was initialized. If we get no
      // extracted items, reinitialize with the alternate strategy and retry once.
      if (items.isEmpty) {
        final fallbackStrategy =
            _segmentationLoadStrategy == _ModelLoadStrategy.buffer
            ? _ModelLoadStrategy.file
            : _ModelLoadStrategy.buffer;

        AppLogger.w(
          'MlService: Full-body segmentation returned 0 items via '
          '${_segmentationLoadStrategy.name}; retrying via '
          '${fallbackStrategy.name}',
        );

        final reloaded = await _initSegmentation(
          forceReload: true,
          preferredStrategy: fallbackStrategy,
        );
        if (reloaded) {
          items = await _segmentFullBodyPhotoOnce(imagePath);
        }
      }

      AppLogger.d('MlService: Total items extracted: ${items.length}');
      return items;
    } catch (e) {
      AppLogger.e('MlService: Full body segmentation error: $e');
      return [];
    }
  }

  static Future<List<SegmentedItem>> _segmentFullBodyPhotoOnce(
    String imagePath,
  ) async {
    final file = File(imagePath);
    final bytes = await file.readAsBytes();
    final originalImage = img.decodeImage(bytes);
    if (originalImage == null) return [];

    // Resize for processing
    final resizedImage = img.copyResize(
      originalImage,
      width: _segmentationInputSize,
      height: _segmentationInputSize,
      interpolation: img.Interpolation.linear,
    );

    // Run segmentation
    final input = _imageToFloat32(resizedImage);
    final output = List.generate(
      1,
      (_) => List.generate(
        _segmentationInputSize,
        (_) => List.generate(
          _segmentationInputSize,
          (_) => List.filled(_segmentationNumClasses, 0.0),
        ),
      ),
    );

    _segmentationInterpreter!.run(input, output);

    final mask = _processOutput(output[0]);
    final items = <SegmentedItem>[];

    // Define all clothing classes to extract (10 classes: indices 3-12)
    // Each maps to: SegmentClass, fallback ClothingCategory
    final clothingClasses = [
      (SegmentClass.upperClothes, ClothingCategory.shirt, 'Upper Clothes'),
      (SegmentClass.pants, ClothingCategory.pants, 'Pants'),
      (SegmentClass.skirt, ClothingCategory.skirt, 'Skirt'),
      (SegmentClass.dress, ClothingCategory.dress, 'Dress'),
      (SegmentClass.shoes, ClothingCategory.shoes, 'Shoes'),
      (SegmentClass.hat, ClothingCategory.hat, 'Hat'),
      (SegmentClass.sunglasses, ClothingCategory.sunglasses, 'Sunglasses'),
      (SegmentClass.bag, ClothingCategory.bag, 'Bag'),
      (SegmentClass.belt, ClothingCategory.belt, 'Belt'),
      (SegmentClass.scarf, ClothingCategory.scarf, 'Scarf'),
    ];

    // Extract each clothing class
    final scaleX = originalImage.width / _segmentationInputSize;
    final scaleY = originalImage.height / _segmentationInputSize;

    for (final (segmentClass, fallbackCategory, label) in clothingClasses) {
      final clothingMask = _createMask(mask, segmentClass.classIndex);
      if (_hasMaskContent(clothingMask, segmentClass)) {
        AppLogger.d('MlService: Extracting $label...');

        // Get bounding box info
        final bbox = _getBoundingBox(
          clothingMask,
          _segmentationInputSize,
          _segmentationInputSize,
          scaleX,
          scaleY,
          originalImage.width,
          originalImage.height,
        );
        if (bbox == null) continue;

        // Extract CLEAN crop for display (no pixelation!)
        final cleanCrop = _extractCleanCrop(
          originalImage,
          clothingMask,
          _segmentationInputSize,
          _segmentationInputSize,
        );
        if (cleanCrop == null) continue;

        // Classifier with sanity check for upper_clothes
        // Rejects invalid predictions (handbag, flip flops, etc.)
        ClothingCategory? classifiedCategory;
        if (segmentClass == SegmentClass.upperClothes) {
          classifiedCategory = await _classifyUpperClothes(cleanCrop);
          if (classifiedCategory != null) {
            AppLogger.d('MlService: Classifier -> ${classifiedCategory.name}');
          } else {
            AppLogger.w(
              'MlService: Classifier failed/rejected, using fallback',
            );
          }
        }

        // Save the CLEAN crop for display
        final path = await _saveExtractedItem(cleanCrop);
        if (path != null) {
          final category = classifiedCategory ?? fallbackCategory;
          items.add(
            SegmentedItem(
              imagePath: path,
              suggestedCategory: category,
              detailedType: null, // Using heuristics, not classifier
              dominantColor: await _extractDominantColor(cleanCrop),
            ),
          );
          AppLogger.d('MlService: Extracted $label -> ${category.name}');
        }
      }
    }

    return items;
  }

  /// Convert image to Float32 input tensor [1, 256, 256, 3]
  static List<List<List<List<double>>>> _imageToFloat32(img.Image image) {
    final result = List.generate(
      1,
      (_) => List.generate(
        _segmentationInputSize,
        (y) => List.generate(_segmentationInputSize, (x) {
          final pixel = image.getPixel(x, y);
          return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
        }),
      ),
    );
    return result;
  }

  /// Process model output to get class indices
  static List<List<int>> _processOutput(List<List<List<double>>> output) {
    final mask = List.generate(_segmentationInputSize, (y) {
      return List.generate(_segmentationInputSize, (x) {
        // Find class with highest probability
        int maxClass = 0;
        double maxProb = output[y][x][0];
        for (int c = 1; c < _segmentationNumClasses; c++) {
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
    final mask = Uint8List(_segmentationInputSize * _segmentationInputSize);
    for (int y = 0; y < _segmentationInputSize; y++) {
      for (int x = 0; x < _segmentationInputSize; x++) {
        mask[y * _segmentationInputSize + x] =
            segmentationMask[y][x] == targetClass ? 255 : 0;
      }
    }
    return mask;
  }

  /// Per-class adaptive pixel thresholds.
  ///
  /// Large items (upperClothes, pants, dress) must fill ≥2% of the mask grid
  /// before being treated as detected — rules out stray noise pixels.
  /// Small accessories (belt, sunglasses, scarf) keep the original 0.1% so
  /// they are not silently dropped in full-body shots.
  static const Map<SegmentClass, double> _maskThresholds = {
    SegmentClass.upperClothes: 0.02, // 2% — large garment
    SegmentClass.pants: 0.02, // 2% — large garment
    SegmentClass.dress: 0.02, // 2% — covers most of body
    SegmentClass.skirt: 0.005, // 0.5% — lowered from 1% for shorter skirts
    SegmentClass.shoes: 0.002, // 0.2% — smaller item, often small in full body
    SegmentClass.bag: 0.002, // 0.2% — clutch or handbag can be small
    SegmentClass.hat: 0.002, // 0.2% — head-area item, scales similarly to shoes
    SegmentClass.belt: 0.001, // 0.1% — thin strip in full-body shot
    SegmentClass.sunglasses: 0.001, // 0.1% — very small in full-body shot
    SegmentClass.scarf: 0.001, // 0.1% — can be partially visible
  };

  /// Check if mask has enough content for the given clothing class.
  /// Uses per-class adaptive thresholds to avoid dropping small accessories
  /// while still filtering noise on large-item classes.
  static bool _hasMaskContent(Uint8List mask, SegmentClass segmentClass) {
    final threshold = _maskThresholds[segmentClass] ?? 0.001; // fallback: 0.1%
    final minPixels =
        (_segmentationInputSize * _segmentationInputSize * threshold).round();
    int count = 0;
    for (final pixel in mask) {
      if (pixel > 0) {
        count++;
        if (count > minPixels) return true; // early-exit once threshold met
      }
    }
    return false;
  }

  /// Extract bounding box info from mask
  static _BoundingBox? _getBoundingBox(
    Uint8List mask,
    int maskWidth,
    int maskHeight,
    double scaleX,
    double scaleY,
    int originalWidth,
    int originalHeight,
  ) {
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
    const padding = 10;
    minX = (minX - padding).clamp(0, maskWidth - 1);
    maxX = (maxX + padding).clamp(0, maskWidth - 1);
    minY = (minY - padding).clamp(0, maskHeight - 1);
    maxY = (maxY + padding).clamp(0, maskHeight - 1);

    // Map to original image coordinates
    final origMinX = (minX * scaleX).round().clamp(0, originalWidth - 1);
    final origMaxX = (maxX * scaleX).round().clamp(0, originalWidth - 1);
    final origMinY = (minY * scaleY).round().clamp(0, originalHeight - 1);
    final origMaxY = (maxY * scaleY).round().clamp(0, originalHeight - 1);

    return _BoundingBox(
      maskMinX: minX,
      maskMaxX: maxX,
      maskMinY: minY,
      maskMaxY: maxY,
      origMinX: origMinX,
      origMaxX: origMaxX,
      origMinY: origMinY,
      origMaxY: origMaxY,
      scaleX: scaleX,
      scaleY: scaleY,
    );
  }

  /// Extract CLEAN bounding box crop from original image (for display - no pixelation)
  static img.Image? _extractCleanCrop(
    img.Image original,
    Uint8List mask,
    int maskWidth,
    int maskHeight,
  ) {
    try {
      final scaleX = original.width / maskWidth;
      final scaleY = original.height / maskHeight;

      final bbox = _getBoundingBox(
        mask,
        maskWidth,
        maskHeight,
        scaleX,
        scaleY,
        original.width,
        original.height,
      );
      if (bbox == null) return null;

      // Crop the region - CLEAN, no mask applied
      return img.copyCrop(
        original,
        x: bbox.origMinX,
        y: bbox.origMinY,
        width: bbox.origMaxX - bbox.origMinX,
        height: bbox.origMaxY - bbox.origMinY,
      );
    } catch (e) {
      AppLogger.d('MlService: Failed to extract clean crop: $e');
      return null;
    }
  }

  /// Apply mask to create white-background image (for classifier only)
  /// Currently unused - classifier is disabled
  // ignore: unused_element
  static img.Image _applyMaskForClassifier(
    img.Image cleanCrop,
    Uint8List mask,
    int maskWidth,
    int maskHeight,
    _BoundingBox bbox,
  ) {
    final masked = img.Image.from(cleanCrop);

    for (int y = 0; y < masked.height; y++) {
      for (int x = 0; x < masked.width; x++) {
        final maskX = ((bbox.origMinX + x) / bbox.scaleX).round().clamp(
          0,
          maskWidth - 1,
        );
        final maskY = ((bbox.origMinY + y) / bbox.scaleY).round().clamp(
          0,
          maskHeight - 1,
        );

        if (mask[maskY * maskWidth + maskX] == 0) {
          masked.setPixel(x, y, img.ColorRgba8(255, 255, 255, 255));
        }
      }
    }

    return masked;
  }

  /// Extract masked region from original image (legacy - now extracts clean crop)
  static Future<img.Image?> _extractMaskedRegion(
    img.Image original,
    Uint8List mask,
    int maskWidth,
    int maskHeight,
  ) async {
    return _extractCleanCrop(original, mask, maskWidth, maskHeight);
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
      AppLogger.d('MlService: Failed to save extracted item: $e');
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

  /// Categorize clothing based on dominant segment class in mask
  static ClothingCategory _categorizeFromPosition(List<List<int>> mask) {
    // Check which segment class has the most pixels
    final classCounts = List.filled(_segmentationNumClasses, 0);
    for (int y = 0; y < _segmentationInputSize; y++) {
      for (int x = 0; x < _segmentationInputSize; x++) {
        classCounts[mask[y][x]]++;
      }
    }

    // Find the dominant clothing class (excluding background, skin, hair: classes 0-2)
    int dominantClass = SegmentClass.upperClothes.classIndex;
    int maxCount = 0;
    for (int i = 3; i < _segmentationNumClasses; i++) {
      if (classCounts[i] > maxCount) {
        maxCount = classCounts[i];
        dominantClass = i;
      }
    }

    // Map granular segment classes to ClothingCategory
    switch (dominantClass) {
      case 3: // upper_clothes
        return ClothingCategory.tshirt;
      case 4: // pants
        return ClothingCategory.pants;
      case 5: // skirt
        return ClothingCategory.skirt;
      case 6: // dress
        return ClothingCategory.dress;
      case 7: // shoes
        return ClothingCategory.sneakers;
      case 8: // hat
        return ClothingCategory.hat;
      case 9: // sunglasses
        return ClothingCategory.sunglasses;
      case 10: // bag
        return ClothingCategory.bag;
      case 11: // belt
        return ClothingCategory.belt;
      case 12: // scarf
        return ClothingCategory.scarf;
      default:
        return ClothingCategory.tshirt;
    }
  }

  /// Clean up resources
  static void dispose() {
    _segmentationInterpreter?.close();
    _segmentationInterpreter = null;
    _classifierInterpreter?.close();
    _classifierInterpreter = null;
  }
}

// Sleeve length detection enum for upper_clothes heuristics
enum _SleeveLength { sleeveless, short, threeFourth, long }

// Extension on MlService for visual heuristics
extension _UpperClothesHeuristics on MlService {
  /// Categorize upper_clothes using visual heuristics
  /// Kept for potential future use — currently overridden by the TFLite classifier.
  // ignore: unused_element
  static ClothingCategory categorizeUpperClothesHeuristic(img.Image crop) {
    final sleeveLength = _detectSleeveLength(crop);

    switch (sleeveLength) {
      case _SleeveLength.sleeveless:
        return ClothingCategory.tank;
      case _SleeveLength.short:
        return ClothingCategory.tshirt;
      case _SleeveLength.threeFourth:
      case _SleeveLength.long:
        return _refineLongSleeveItem(crop);
    }
  }

  static ClothingCategory _refineLongSleeveItem(img.Image crop) {
    if (_detectHood(crop)) return ClothingCategory.hoodie;

    final edgeComplexity = _calculateEdgeComplexity(crop);
    if (edgeComplexity > 0.7) return ClothingCategory.jacket;

    final colorVariance = _calculateColorVariance(crop);
    if (colorVariance < 0.15) return ClothingCategory.sweater;

    return ClothingCategory.shirt;
  }

  static _SleeveLength _detectSleeveLength(img.Image crop) {
    final height = crop.height;
    final width = crop.width;
    int armPixelCount = 0;
    int totalSampled = 0;

    final startY = (height * 2 / 3).toInt();
    for (int y = startY; y < height; y++) {
      for (int x = 0; x < width ~/ 4; x++) {
        if (crop.getPixel(x, y).a > 128) armPixelCount++;
        totalSampled++;
      }
      for (int x = width - width ~/ 4; x < width; x++) {
        if (crop.getPixel(x, y).a > 128) armPixelCount++;
        totalSampled++;
      }
    }

    final armCoverage = totalSampled > 0 ? armPixelCount / totalSampled : 0.0;
    if (armCoverage > 0.4) return _SleeveLength.long;
    if (armCoverage > 0.2) return _SleeveLength.threeFourth;
    if (armCoverage > 0.05) return _SleeveLength.short;
    return _SleeveLength.sleeveless;
  }

  static bool _detectHood(img.Image crop) {
    final topRegionHeight = (crop.height * 0.15).toInt();
    if (topRegionHeight < 10) return false;

    int hoodPixels = 0, totalPixels = 0;
    for (int y = 0; y < topRegionHeight; y++) {
      for (int x = crop.width ~/ 3; x < crop.width * 2 ~/ 3; x++) {
        if (crop.getPixel(x, y).a > 128) hoodPixels++;
        totalPixels++;
      }
    }

    return totalPixels > 0 && (hoodPixels / totalPixels) > 0.5;
  }

  static double _calculateEdgeComplexity(img.Image crop) {
    int edgeCount = 0, totalChecked = 0;

    for (int y = 1; y < crop.height - 1; y += 4) {
      for (int x = 1; x < crop.width - 1; x += 4) {
        final center = crop.getPixel(x, y);
        final right = crop.getPixel(x + 1, y);
        final bottom = crop.getPixel(x, y + 1);

        final diffR = (center.r - right.r).abs() + (center.r - bottom.r).abs();
        final diffG = (center.g - right.g).abs() + (center.g - bottom.g).abs();
        final diffB = (center.b - bottom.b).abs() + (center.b - bottom.b).abs();

        if ((diffR + diffG + diffB) > 100) edgeCount++;
        totalChecked++;
      }
    }

    return totalChecked > 0 ? edgeCount / totalChecked : 0.0;
  }

  static double _calculateColorVariance(img.Image crop) {
    final colors = <int>[];

    for (int y = 0; y < crop.height; y += 4) {
      for (int x = 0; x < crop.width; x += 4) {
        final pixel = crop.getPixel(x, y);
        if (pixel.a < 128) continue;

        final r = (pixel.r.toInt() ~/ 32) * 32;
        final g = (pixel.g.toInt() ~/ 32) * 32;
        final b = (pixel.b.toInt() ~/ 32) * 32;
        colors.add((r << 16) | (g << 8) | b);
      }
    }

    if (colors.isEmpty) return 0.0;
    return (colors.toSet().length / colors.length).clamp(0.0, 1.0);
  }
}
