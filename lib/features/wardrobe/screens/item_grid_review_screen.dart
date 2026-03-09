import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/clothing_item.dart';
import '../../../services/ml_service.dart';
import '../../../services/database_service.dart';
import 'item_review_screen.dart';

/// Data class for items being reviewed in the grid
/// Stores all editable fields so user can edit in ItemReviewScreen and return to grid
class ReviewItem {
  String imagePath;
  ClothingCategory category;
  String? dominantColor;
  List<String>? colors;
  ClothingMaterial? material;
  String? customMaterialName;
  FitType? fit;
  String? customFitName;
  StyleType? style;
  String? customStyleName;
  Pattern? pattern;
  String? customPatternName;
  List<Season> seasons;
  ClothingSize? size;
  NumericSize? numericSize;
  FootwearSize? footwearSize;
  FootwearStyle? footwearStyle;
  AccessoryType? accessoryType;
  String? occasion;
  String? drapingStyle;
  String? brand;
  String? notes;
  bool isSelected;
  bool isSaved;
  bool isEdited;

  ReviewItem({
    required this.imagePath,
    required this.category,
    this.dominantColor,
    this.colors,
    this.material,
    this.customMaterialName,
    this.fit,
    this.customFitName,
    this.style,
    this.customStyleName,
    this.pattern,
    this.customPatternName,
    this.seasons = const [],
    this.size,
    this.numericSize,
    this.footwearSize,
    this.footwearStyle,
    this.accessoryType,
    this.occasion,
    this.drapingStyle,
    this.brand,
    this.notes,
    this.isSelected = true,
    this.isSaved = false,
    this.isEdited = false,
  });

  /// Create from SegmentedItem
  factory ReviewItem.fromSegmented(SegmentedItem item) {
    return ReviewItem(
      imagePath: item.imagePath,
      category: item.suggestedCategory,
      dominantColor: item.dominantColor,
      colors: item.dominantColor != null ? [item.dominantColor!] : null,
    );
  }
}

/// Grid-based review screen for multiple detected items
/// Allows users to select/deselect items, edit individual items, and bulk-add all selected
class ItemGridReviewScreen extends StatefulWidget {
  final List<SegmentedItem> detectedItems;
  final VoidCallback? onComplete;

  const ItemGridReviewScreen({
    super.key,
    required this.detectedItems,
    this.onComplete,
  });

  @override
  State<ItemGridReviewScreen> createState() => _ItemGridReviewScreenState();
}

class _ItemGridReviewScreenState extends State<ItemGridReviewScreen> {
  late List<ReviewItem> _items;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _items = widget.detectedItems
        .map((i) => ReviewItem.fromSegmented(i))
        .toList();
  }

  int get _selectedCount =>
      _items.where((i) => i.isSelected && !i.isSaved).length;
  int get _savedCount => _items.where((i) => i.isSaved).length;
  int get _totalUnsaved => _items.where((i) => !i.isSaved).length;

  void _toggleSelection(int index) {
    if (_items[index].isSaved) return; // Can't toggle saved items
    setState(() {
      _items[index].isSelected = !_items[index].isSelected;
    });
  }

  void _selectAll() {
    setState(() {
      for (var item in _items) {
        if (!item.isSaved) {
          item.isSelected = true;
        }
      }
    });
  }

  void _deselectAll() {
    setState(() {
      for (var item in _items) {
        if (!item.isSaved) {
          item.isSelected = false;
        }
      }
    });
  }

  Future<void> _editItem(int index) async {
    final item = _items[index];
    if (item.isSaved) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ItemReviewScreen(
          imagePath: item.imagePath,
          suggestedCategory: item.category,
          suggestedColor: item.dominantColor,
          // Pass current values for editing
          initialMaterial: item.material,
          initialFit: item.fit,
          initialStyle: item.style,
          initialPattern: item.pattern,
          initialSeasons: item.seasons,
          initialSize: item.size,
          initialNumericSize: item.numericSize,
          initialFootwearSize: item.footwearSize,
          initialFootwearStyle: item.footwearStyle,
          initialAccessoryType: item.accessoryType,
          initialOccasion: item.occasion,
          initialDrapingStyle: item.drapingStyle,
          initialBrand: item.brand,
          initialNotes: item.notes,
          initialCustomFitName: item.customFitName,
          initialCustomStyleName: item.customStyleName,
          initialCustomPatternName: item.customPatternName,
          initialCustomMaterialName: item.customMaterialName,
          // Apply edits and return to grid
          onApply: (editedData) {
            setState(() {
              _items[index].imagePath = editedData.imagePath;
              _items[index].category = editedData.category;
              _items[index].dominantColor = editedData.dominantColor;
              _items[index].colors = editedData.colors;
              _items[index].material = editedData.material;
              _items[index].customMaterialName = editedData.customMaterialName;
              _items[index].fit = editedData.fit;
              _items[index].customFitName = editedData.customFitName;
              _items[index].style = editedData.style;
              _items[index].customStyleName = editedData.customStyleName;
              _items[index].pattern = editedData.pattern;
              _items[index].customPatternName = editedData.customPatternName;
              _items[index].seasons = editedData.seasons;
              _items[index].size = editedData.size;
              _items[index].numericSize = editedData.numericSize;
              _items[index].footwearSize = editedData.footwearSize;
              _items[index].footwearStyle = editedData.footwearStyle;
              _items[index].accessoryType = editedData.accessoryType;
              _items[index].occasion = editedData.occasion;
              _items[index].drapingStyle = editedData.drapingStyle;
              _items[index].brand = editedData.brand;
              _items[index].notes = editedData.notes;
              _items[index].isEdited = true;
            });
          },
        ),
      ),
    );
  }

  Future<void> _saveSelectedItems() async {
    final selectedItems = _items
        .where((i) => i.isSelected && !i.isSaved)
        .toList();

    if (selectedItems.isEmpty) return;

    setState(() => _isSaving = true);

    try {
      final appDir = await getApplicationDocumentsDirectory();
      final clothingDir = Directory('${appDir.path}/clothing');
      if (!await clothingDir.exists()) {
        await clothingDir.create(recursive: true);
      }

      int savedCount = 0;

      for (final reviewItem in selectedItems) {
        try {
          // Copy image to permanent storage
          final fileName =
              '${DateTime.now().millisecondsSinceEpoch}_$savedCount.jpg';
          final savedPath = '${clothingDir.path}/$fileName';
          await File(reviewItem.imagePath).copy(savedPath);

          // Create ClothingItem with all edited data
          final item = ClothingItem(
            imagePath: savedPath,
            categoryIndex: reviewItem.category.index,
            dominantColor: reviewItem.dominantColor,
            colors: reviewItem.colors,
            materialIndex: reviewItem.material?.index,
            customMaterialName: reviewItem.customMaterialName,
            fitIndex: reviewItem.fit?.index,
            customFitName: reviewItem.customFitName,
            styleIndex: reviewItem.style?.index,
            customStyleName: reviewItem.customStyleName,
            patternIndex: reviewItem.pattern?.index,
            customPatternName: reviewItem.customPatternName,
            seasonIndices: reviewItem.seasons.isNotEmpty
                ? reviewItem.seasons.map((s) => s.index).toList()
                : null,
            sizeIndex: reviewItem.size?.index,
            numericSizeIndex: reviewItem.numericSize?.index,
            footwearSizeIndex: reviewItem.footwearSize?.index,
            footwearStyleIndex: reviewItem.footwearStyle?.index,
            accessoryTypeIndex: reviewItem.accessoryType?.index,
            occasion: reviewItem.occasion,
            drapingStyle: reviewItem.drapingStyle,
            brand: reviewItem.brand,
            notes: reviewItem.notes,
            wearCount: 0,
            laundryThreshold: AppConstants.defaultLaundryThreshold,
          );

          // Save to database
          await DatabaseService.saveClothingItem(item);

          // Mark as saved
          setState(() {
            final idx = _items.indexOf(reviewItem);
            if (idx != -1) {
              _items[idx].isSaved = true;
              _items[idx].isSelected = false;
            }
          });

          savedCount++;
        } catch (e) {
          debugPrint('Error saving item: $e');
        }
      }

      if (mounted) {
        context.showSnackBarNow(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle,
                  color: Colors.white,
                ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Awesome! Added $savedCount item(s) to your wardrobe.',
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(16),
            duration: const Duration(seconds: 4),
          ),
        );

        // Check if all items are now saved
        if (_items.every((i) => i.isSaved)) {
          _completeReview();
        }
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBarNow(
          SnackBar(
            content: Text('Error saving items: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _completeReview() {
    widget.onComplete?.call();
  }

  void _showSkipConfirmation() {
    final unsavedCount = _items.where((i) => !i.isSaved).length;
    if (unsavedCount == 0) {
      _completeReview();
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: const Text('Skip remaining items?'),
        content: Text(
          '$unsavedCount item(s) have not been added to your wardrobe. Are you sure you want to skip them?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _completeReview();
            },
            child: Text('Skip', style: TextStyle(color: AppColors.warning)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allSaved = _items.every((i) => i.isSaved);

    return Scaffold(
      appBar: AppBar(
        title: Text('Review ${_items.length} Items'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            if (allSaved) {
              _completeReview();
            } else {
              _showSkipConfirmation();
            }
          },
        ),
        actions: [
          if (!allSaved) ...[
            TextButton(
              onPressed: _selectedCount == _totalUnsaved
                  ? _deselectAll
                  : _selectAll,
              child: Text(
                _selectedCount == _totalUnsaved ? 'Deselect All' : 'Select All',
              ),
            ),
          ],
          if (allSaved)
            TextButton(onPressed: _completeReview, child: const Text('Done')),
        ],
      ),
      body: Column(
        children: [
          // Progress indicator
          if (_savedCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: context.colors.surface,
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: AppColors.success, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '$_savedCount of ${_items.length} items added',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                  const Spacer(),
                  if (!allSaved)
                    Text(
                      '${_items.length - _savedCount} remaining',
                      style: AppTypography.bodySmall,
                    ),
                ],
              ),
            ),

          // Grid of items
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.75,
              ),
              itemCount: _items.length,
              itemBuilder: (context, index) => _buildItemCard(index),
            ),
          ),

          // Bottom action bar
          if (!allSaved)
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: BoxDecoration(
                color: context.colors.surface,
                border: Border(
                  top: BorderSide(color: context.colors.surfaceBorder),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    // Selection count
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$_selectedCount selected',
                            style: AppTypography.labelLarge,
                          ),
                          Text(
                            'Tap item to edit details',
                            style: AppTypography.bodySmall,
                          ),
                        ],
                      ),
                    ),

                    // Add button
                    ElevatedButton.icon(
                      onPressed: _isSaving || _selectedCount == 0
                          ? null
                          : _saveSelectedItems,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.add),
                      label: Text(_isSaving ? 'Adding...' : 'Add to Wardrobe'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItemCard(int index) {
    final item = _items[index];
    final isSelected = item.isSelected;
    final isSaved = item.isSaved;

    return GestureDetector(
      onTap: () => isSaved ? null : _editItem(index),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSaved
                ? AppColors.success
                : isSelected
                ? context.accentColor
                : context.colors.surfaceBorder,
            width: isSaved || isSelected ? 2 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Image
              Image.file(File(item.imagePath), fit: BoxFit.cover),

              // Gradient overlay at bottom
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.8),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Category label with edited indicator
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.category.label,
                              style: AppTypography.labelLarge.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (item.isEdited && !isSaved)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.info,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Edited',
                                style: AppTypography.bodySmall.copyWith(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                      // Status text
                      if (isSaved)
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: AppColors.success,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Added',
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        )
                      else
                        Text(
                          'Tap to edit',
                          style: AppTypography.bodySmall.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Selection checkbox (top-right)
              if (!isSaved)
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: () => _toggleSelection(index),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? context.accentColor
                            : Colors.black.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? context.accentColor
                              : Colors.white.withValues(alpha: 0.5),
                          width: 2,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 18,
                            )
                          : null,
                    ),
                  ),
                ),

              // Saved badge (top-right)
              if (isSaved)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),

              // Color indicator (top-left)
              if (item.dominantColor != null)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _hexToColor(item.dominantColor!),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms, delay: (index * 50).ms);
  }

  Color _hexToColor(String hex) {
    hex = hex.replaceFirst('#', '');
    if (hex.length == 6) {
      hex = 'FF$hex';
    }
    return Color(int.parse(hex, radix: 16));
  }
}
