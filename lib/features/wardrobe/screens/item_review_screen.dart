import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/expandable_chip_section.dart';
import '../../../models/clothing_item.dart';
import '../../../services/database_service.dart';
import '../../../services/color_service.dart';
import '../../../services/analytics_service.dart';

/// Data class for returning edited item data without saving to database
class EditedItemData {
  final String imagePath;
  final ClothingCategory category;
  final String? dominantColor;
  final List<String>? colors;
  final ClothingMaterial? material;
  final String? customMaterialName;
  final FitType? fit;
  final String? customFitName;
  final StyleType? style;
  final String? customStyleName;
  final Pattern? pattern;
  final String? customPatternName;
  final List<Season> seasons;
  final ClothingSize? size;
  final NumericSize? numericSize;
  final FootwearSize? footwearSize;
  final FootwearStyle? footwearStyle;
  final AccessoryType? accessoryType;
  final String? occasion;
  final String? drapingStyle;
  final String? brand;
  final String? notes;

  EditedItemData({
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
  });
}

class ItemReviewScreen extends ConsumerStatefulWidget {
  final String imagePath;
  final VoidCallback? onSave;
  final VoidCallback? onDiscard; // Optional discard callback for full-body mode
  final ClothingItem? existingItem; // For editing existing items
  final ClothingCategory? suggestedCategory; // AI-suggested category
  final String? suggestedColor; // AI-suggested dominant color
  final void Function(EditedItemData)?
  onApply; // Return edits without saving (for grid review)

  // Pre-filled values when editing from grid
  final ClothingMaterial? initialMaterial;
  final FitType? initialFit;
  final StyleType? initialStyle;
  final Pattern? initialPattern;
  final List<Season>? initialSeasons;
  final ClothingSize? initialSize;
  final NumericSize? initialNumericSize;
  final FootwearSize? initialFootwearSize;
  final FootwearStyle? initialFootwearStyle;
  final AccessoryType? initialAccessoryType;
  final String? initialOccasion;
  final String? initialDrapingStyle;
  final String? initialBrand;
  final String? initialNotes;
  final String? initialCustomFitName;
  final String? initialCustomStyleName;
  final String? initialCustomPatternName;
  final String? initialCustomMaterialName;

  const ItemReviewScreen({
    super.key,
    required this.imagePath,
    this.onSave,
    this.onDiscard,
    this.existingItem,
    this.suggestedCategory,
    this.suggestedColor,
    this.onApply,
    this.initialMaterial,
    this.initialFit,
    this.initialStyle,
    this.initialPattern,
    this.initialSeasons,
    this.initialSize,
    this.initialNumericSize,
    this.initialFootwearSize,
    this.initialFootwearStyle,
    this.initialAccessoryType,
    this.initialOccasion,
    this.initialDrapingStyle,
    this.initialBrand,
    this.initialNotes,
    this.initialCustomFitName,
    this.initialCustomStyleName,
    this.initialCustomPatternName,
    this.initialCustomMaterialName,
  });

  @override
  ConsumerState<ItemReviewScreen> createState() => _ItemReviewScreenState();
}

class _ItemReviewScreenState extends ConsumerState<ItemReviewScreen> {
  late ClothingCategory _selectedCategory;
  ClothingMaterial? _selectedMaterial;
  FitType? _selectedFit;
  StyleType? _selectedStyle;
  AccessoryType? _selectedAccessoryType;
  ClothingSize? _selectedSize;
  NumericSize? _selectedNumericSize;
  FootwearSize? _selectedFootwearSize;
  FootwearStyle? _selectedFootwearStyle;
  String _brandText = '';
  String _notesText = '';

  String? _dominantColor;
  String? _customMaterialName;
  String? _customFitName;
  String? _customStyleName;
  String? _customPatternName;
  String? _occasion; // For ethnic wear
  String? _drapingStyle; // For sarees
  Pattern? _selectedPattern; // Pattern selection
  List<Season> _selectedSeasons = []; // Multiple seasons can be selected
  List<String> _detectedColors = [];
  bool _isAnalyzing = true;
  bool _isSaving = false;
  late String _imagePath; // Track current image path (mutable for cropping)

  // Ethnic occasion options
  static const List<String> _occasionOptions = [
    'Daily',
    'Casual',
    'Festival',
    'Wedding',
    'Formal',
  ];

  // Draping style options for sarees
  static const List<String> _drapingStyleOptions = [
    'Nivi',
    'Bengali',
    'Gujarati',
    'Maharashtrian',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _imagePath = widget.imagePath; // Initialize with original path
    if (widget.existingItem != null) {
      // Editing existing saved item
      _selectedCategory = widget.existingItem!.category;
      _selectedMaterial = widget.existingItem!.material;
      _selectedFit = widget.existingItem!.fit;
      _selectedStyle = widget.existingItem!.style;
      _selectedAccessoryType = widget.existingItem!.accessoryType;
      _selectedSize = widget.existingItem!.size;
      _selectedNumericSize = widget.existingItem!.numericSize;
      _selectedFootwearSize = widget.existingItem!.footwearSize;
      _selectedFootwearStyle = widget.existingItem!.footwearStyle;
      _brandText = widget.existingItem!.brand ?? '';
      _notesText = widget.existingItem!.notes ?? '';
      _dominantColor = widget.existingItem!.dominantColor;
      _detectedColors = widget.existingItem!.colors ?? [];
      _customMaterialName = widget.existingItem!.customMaterialName;
      _customFitName = widget.existingItem!.customFitName;
      _customStyleName = widget.existingItem!.customStyleName;
      _customPatternName = widget.existingItem!.customPatternName;
      _occasion = widget.existingItem!.occasion;
      _drapingStyle = widget.existingItem!.drapingStyle;
      _selectedPattern = widget.existingItem!.pattern;
      _selectedSeasons = widget.existingItem!.seasons;
      _isAnalyzing = false;
    } else {
      // New item - use AI suggestions and/or initial values from grid
      _selectedCategory = widget.suggestedCategory ?? ClothingCategory.tshirt;

      // Apply initial values (from grid review edits)
      _selectedMaterial = widget.initialMaterial;
      _selectedFit = widget.initialFit;
      _selectedStyle = widget.initialStyle;
      _selectedPattern = widget.initialPattern;
      _selectedSeasons = widget.initialSeasons ?? [];
      _selectedSize = widget.initialSize;
      _selectedNumericSize = widget.initialNumericSize;
      _selectedFootwearSize = widget.initialFootwearSize;
      _selectedFootwearStyle = widget.initialFootwearStyle;
      _selectedAccessoryType = widget.initialAccessoryType;
      _occasion = widget.initialOccasion;
      _drapingStyle = widget.initialDrapingStyle;
      _customFitName = widget.initialCustomFitName;
      _customStyleName = widget.initialCustomStyleName;
      _customPatternName = widget.initialCustomPatternName;
      _customMaterialName = widget.initialCustomMaterialName;
      _brandText = widget.initialBrand ?? '';
      _notesText = widget.initialNotes ?? '';

      if (widget.suggestedColor != null) {
        _dominantColor = widget.suggestedColor;
        _detectedColors = [widget.suggestedColor!];
      }
      _analyzeImage();
    }
  }

  Future<void> _analyzeImage() async {
    try {
      // Extract colors from image
      final colors = await ColorService.extractColors(_imagePath);
      if (mounted) {
        setState(() {
          _dominantColor = colors.isNotEmpty ? colors.first : null;
          _detectedColors = colors;
          _isAnalyzing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  Future<void> _showColorPicker() async {
    Color pickerColor = _dominantColor != null
        ? Color(int.parse(_dominantColor!.replaceAll('#', '0xFF')))
        : context.accentColor;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pick a color'),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: pickerColor,
            onColorChanged: (color) => pickerColor = color,
            pickerAreaHeightPercent: 0.8,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _dominantColor =
                    '#${pickerColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
              });
              Navigator.pop(context);
            },
            child: const Text('Select'),
          ),
        ],
      ),
    );
  }

  Future<void> _cropCurrentImage() async {
    try {
      // Load image as bytes
      final imageFile = File(_imagePath);
      final imageBytes = await imageFile.readAsBytes();

      // Show crop dialog
      final croppedData = await showDialog<Uint8List>(
        // ignore: use_build_context_synchronously
        context: context,
        barrierDismissible: false,
        builder: (context) => _CropDialog(imageBytes: imageBytes),
      );

      if (croppedData != null && mounted) {
        // Save cropped image to temporary file
        final tempDir = await getApplicationDocumentsDirectory();
        final croppedPath =
            '${tempDir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await File(croppedPath).writeAsBytes(croppedData);

        setState(() {
          _imagePath = croppedPath;
        });

        // Re-analyze the cropped image
        await _analyzeImage();
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBarNow(
          SnackBar(
            content: Text('Error cropping image: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Check if we're in edit mode (from grid review)
  bool get _isEditMode => widget.onApply != null;

  /// Apply edits and return to grid without saving to database
  void _applyEdits() {
    final editedData = EditedItemData(
      imagePath: _imagePath,
      category: _selectedCategory,
      dominantColor: _dominantColor,
      colors: _detectedColors.isNotEmpty ? _detectedColors : null,
      material: _selectedMaterial,
      customMaterialName: _selectedMaterial == ClothingMaterial.other
          ? _customMaterialName
          : null,
      fit: _selectedFit,
      customFitName: _selectedFit == FitType.other ? _customFitName : null,
      style: _selectedStyle,
      customStyleName: _selectedStyle == StyleType.other
          ? _customStyleName
          : null,
      pattern: _selectedPattern,
      customPatternName: _selectedPattern == Pattern.other
          ? _customPatternName
          : null,
      seasons: _selectedSeasons,
      size: _selectedSize,
      numericSize: _selectedNumericSize,
      footwearSize: _selectedFootwearSize,
      footwearStyle: _selectedFootwearStyle,
      accessoryType: _selectedAccessoryType,
      occasion: _selectedCategory.isEthnic ? _occasion : null,
      drapingStyle: _selectedCategory == ClothingCategory.saree
          ? _drapingStyle
          : null,
      brand: _brandText.isNotEmpty ? _brandText.trim() : null,
      notes: _notesText.isNotEmpty ? _notesText.trim() : null,
    );

    Navigator.of(context).pop();
    widget.onApply?.call(editedData);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Edit Item' : 'Review Item'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        actions: [
          // Skip button (only show if onDiscard callback exists and not in edit mode)
          if (widget.onDiscard != null && !_isEditMode)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onDiscard?.call();
              },
              child: const Text('Skip'),
            ),
          // Apply button (in edit mode from grid)
          if (_isEditMode)
            TextButton(onPressed: _applyEdits, child: const Text('Apply')),
          // Save button (only show if not in edit mode, or show alongside Apply)
          if (!_isEditMode)
            TextButton(
              onPressed: _isSaving ? null : _saveItem,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Preview with Detected Label Badge
            _buildImagePreview(),

            const SizedBox(height: 24),

            // Detected Colors Section
            if (_isAnalyzing)
              _buildLoadingSection('Analyzing colors...')
            else if (_detectedColors.isNotEmpty)
              _buildColorSection(),

            const SizedBox(height: 20),

            // ═══════════════════════════════════════════════════════════════
            // CATEGORY - Always visible, required
            // ═══════════════════════════════════════════════════════════════
            ExpandableChipSection<ClothingCategory>(
              title: 'Category',
              icon: Icons.category_outlined,
              options: ClothingCategory.values,
              selectedValue: _selectedCategory,
              labelBuilder: (c) => c.label,
              onSelected: (c) => setState(() {
                _selectedCategory = c ?? ClothingCategory.tshirt;
                // Reset category-specific fields when category changes
                _selectedAccessoryType = null;
                _selectedFootwearSize = null;
                _selectedFootwearStyle = null;
                _selectedSize = null;
                _selectedNumericSize = null;
                _occasion = null;
                _drapingStyle = null;
              }),
              isRequired: true,
              initiallyExpanded: false,
            ),

            const SizedBox(height: 12),

            // ═══════════════════════════════════════════════════════════════
            // SIZE - Contextual based on category (expanded by default)
            // ═══════════════════════════════════════════════════════════════
            _buildSizeSection(),

            // ═══════════════════════════════════════════════════════════════
            // STYLE & FIT - Secondary details (collapsed)
            // ═══════════════════════════════════════════════════════════════
            const SizedBox(height: 12),
            ExpandableChipSection<StyleType>(
              title: 'Style',
              icon: Icons.style_outlined,
              options: StyleType.values,
              selectedValue: _selectedStyle,
              labelBuilder: (s) => s.label,
              onSelected: (s) => setState(() => _selectedStyle = s),
              initiallyExpanded: false,
              otherOption: StyleType.other,
              customValue: _customStyleName,
              onCustomValueChanged: (v) => setState(() => _customStyleName = v),
            ),

            const SizedBox(height: 12),
            ExpandableChipSection<FitType>(
              title: 'Fit',
              icon: Icons.straighten_outlined,
              options: FitType.values,
              selectedValue: _selectedFit,
              labelBuilder: (f) => f.label,
              onSelected: (f) => setState(() => _selectedFit = f),
              initiallyExpanded: false,
              otherOption: FitType.other,
              customValue: _customFitName,
              onCustomValueChanged: (v) => setState(() => _customFitName = v),
            ),

            const SizedBox(height: 12),
            ExpandableChipSection<Pattern>(
              title: 'Pattern',
              icon: Icons.texture_outlined,
              options: Pattern.values,
              selectedValue: _selectedPattern,
              labelBuilder: (p) => p.label,
              onSelected: (p) => setState(() => _selectedPattern = p),
              initiallyExpanded: false,
              otherOption: Pattern.other,
              customValue: _customPatternName,
              onCustomValueChanged: (v) =>
                  setState(() => _customPatternName = v),
            ),

            // ═══════════════════════════════════════════════════════════════
            // FABRIC & SEASON - Material details (collapsed)
            // ═══════════════════════════════════════════════════════════════
            const SizedBox(height: 12),
            ExpandableChipSection<ClothingMaterial>(
              title: 'Material',
              icon: Icons.layers_outlined,
              options: ClothingMaterial.values,
              selectedValue: _selectedMaterial,
              labelBuilder: (m) => m.label,
              onSelected: (m) => setState(() => _selectedMaterial = m),
              initiallyExpanded: false,
              otherOption: ClothingMaterial.other,
              customValue: _customMaterialName,
              onCustomValueChanged: (v) =>
                  setState(() => _customMaterialName = v),
            ),

            const SizedBox(height: 12),
            ExpandableChipSection<Season>(
              title: 'Season',
              icon: Icons.wb_sunny_outlined,
              options: Season.values,
              selectedValues: _selectedSeasons,
              labelBuilder: (s) => s.label,
              onMultiSelected: (seasons) =>
                  setState(() => _selectedSeasons = seasons),
              allowMultiple: true,
              initiallyExpanded: false,
            ),

            // ═══════════════════════════════════════════════════════════════
            // CATEGORY-SPECIFIC SECTIONS
            // ═══════════════════════════════════════════════════════════════

            // Accessory Type (for accessories)
            if (_selectedCategory.isAccessory) ...[
              const SizedBox(height: 12),
              ExpandableChipSection<AccessoryType>(
                title: 'Accessory Type',
                icon: Icons.watch_outlined,
                options: AccessoryType.values,
                selectedValue: _selectedAccessoryType,
                labelBuilder: (a) => a.label,
                onSelected: (a) => setState(() => _selectedAccessoryType = a),
                initiallyExpanded: true,
              ),
            ],

            // Footwear Style (for footwear)
            if (_selectedCategory.isFootwear) ...[
              const SizedBox(height: 12),
              ExpandableChipSection<FootwearStyle>(
                title: 'Footwear Style',
                icon: Icons.directions_walk_outlined,
                options: FootwearStyle.values,
                selectedValue: _selectedFootwearStyle,
                labelBuilder: (s) => s.label,
                onSelected: (s) => setState(() => _selectedFootwearStyle = s),
                initiallyExpanded: true,
              ),
            ],

            // Ethnic Wear Options
            if (_selectedCategory.isEthnic) ...[
              const SizedBox(height: 12),
              _buildStringChipSection(
                title: 'Occasion',
                icon: Icons.celebration_outlined,
                options: _occasionOptions,
                selectedValue: _occasion,
                onSelected: (o) => setState(() => _occasion = o),
              ),
            ],

            // Saree Draping Style
            if (_selectedCategory == ClothingCategory.saree) ...[
              const SizedBox(height: 12),
              _buildStringChipSection(
                title: 'Draping Style',
                icon: Icons.auto_awesome_outlined,
                options: _drapingStyleOptions,
                selectedValue: _drapingStyle,
                onSelected: (s) => setState(() => _drapingStyle = s),
              ),
            ],

            // ═══════════════════════════════════════════════════════════════
            // ADDITIONAL INFO - Brand & Notes (collapsed)
            // ═══════════════════════════════════════════════════════════════
            const SizedBox(height: 12),
            ExpandableTextField(
              title: 'Brand',
              icon: Icons.sell_outlined,
              value: _brandText,
              hintText: 'e.g., Nike, Zara, H&M',
              onChanged: (v) => setState(() => _brandText = v),
              initiallyExpanded: false,
            ),

            const SizedBox(height: 12),
            ExpandableTextField(
              title: 'Notes',
              icon: Icons.notes_outlined,
              value: _notesText,
              hintText: 'Any additional notes...',
              onChanged: (v) => setState(() => _notesText = v),
              maxLines: 3,
              initiallyExpanded: false,
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreview() {
    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        children: [
          // Image container
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.colors.surfaceBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.file(
                File(_imagePath),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
              ),
            ),
          ),

          // Detected Category Badge
          Positioned(
            top: 16,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    context.accentColor.withValues(alpha: 0.95),
                    AppColors.accentLight.withValues(alpha: 0.85),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    'Detected: ${_selectedCategory.label}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Crop button (bottom-left)
          Positioned(
            bottom: 12,
            left: 12,
            child: Material(
              color: context.colors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: _cropCurrentImage,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.crop, color: context.accentColor, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        'Crop',
                        style: AppTypography.labelMedium.copyWith(
                          color: context.colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildLoadingSection(String text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.surfaceBorder),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(text, style: AppTypography.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildColorSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.palette_outlined,
                size: 20,
                color: _dominantColor != null
                    ? context.accentColor
                    : context.colors.textTertiary,
              ),
              const SizedBox(width: 10),
              Text(
                'Colors',
                style: AppTypography.labelLarge.copyWith(
                  color: _dominantColor != null
                      ? context.colors.textPrimary
                      : context.colors.textSecondary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _showColorPicker,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Custom'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _detectedColors.map((colorHex) {
              final color = _hexToColor(colorHex);
              final isSelected = colorHex == _dominantColor;
              return GestureDetector(
                onTap: () => setState(() => _dominantColor = colorHex),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? context.accentColor
                          : context.colors.surfaceBorder,
                      width: isSelected ? 3 : 1,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: context.accentColor.withValues(alpha: 0.3),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          color: _getContrastColor(color),
                          size: 20,
                        )
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildSizeSection() {
    // Determine which size selector to show based on category
    if (_selectedCategory.isTop ||
        _selectedCategory.isFullBody ||
        _selectedCategory.isOuterwear) {
      return ExpandableChipSection<ClothingSize>(
        title: 'Size',
        icon: Icons.straighten_outlined,
        options: ClothingSize.values,
        selectedValue: _selectedSize,
        labelBuilder: (s) => s.label,
        onSelected: (s) => setState(() => _selectedSize = s),
        initiallyExpanded: true,
      );
    } else if (_selectedCategory.isBottom) {
      return ExpandableChipSection<NumericSize>(
        title: 'Size',
        icon: Icons.straighten_outlined,
        options: NumericSize.values,
        selectedValue: _selectedNumericSize,
        labelBuilder: (n) => n.label,
        onSelected: (n) => setState(() => _selectedNumericSize = n),
        initiallyExpanded: true,
      );
    } else if (_selectedCategory.isFootwear) {
      return ExpandableChipSection<FootwearSize>(
        title: 'Shoe Size',
        icon: Icons.straighten_outlined,
        options: FootwearSize.values,
        selectedValue: _selectedFootwearSize,
        labelBuilder: (s) => s.label,
        onSelected: (s) => setState(() => _selectedFootwearSize = s),
        initiallyExpanded: true,
      );
    }
    // No size section for accessories and some other categories
    return const SizedBox.shrink();
  }

  /// Build a chip section for String options (occasion, draping style)
  Widget _buildStringChipSection({
    required String title,
    required IconData icon,
    required List<String> options,
    required String? selectedValue,
    required void Function(String?) onSelected,
  }) {
    final hasSelection = selectedValue != null;

    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasSelection
              ? context.accentColor.withValues(alpha: 0.3)
              : context.colors.surfaceBorder,
          width: 1,
        ),
      ),
      child: ExpansionTile(
        leading: Icon(
          icon,
          size: 20,
          color: hasSelection
              ? context.accentColor
              : context.colors.textTertiary,
        ),
        title: Text(
          title,
          style: AppTypography.labelLarge.copyWith(
            color: hasSelection
                ? context.colors.textPrimary
                : context.colors.textSecondary,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selectedValue != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: context.accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  selectedValue,
                  style: AppTypography.labelMedium.copyWith(
                    color: context.accentColor,
                  ),
                ),
              ),
            const SizedBox(width: 8),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              color: context.colors.textTertiary,
            ),
          ],
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        collapsedShape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        backgroundColor: Colors.transparent,
        collapsedBackgroundColor: Colors.transparent,
        children: [
          Divider(height: 1, color: context.colors.surfaceBorder),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: options.map((option) {
                final isSelected = selectedValue == option;
                return ChoiceChip(
                  label: Text(option),
                  selected: isSelected,
                  onSelected: (_) => onSelected(isSelected ? null : option),
                  selectedColor: context.accentColor,
                  backgroundColor: context.colors.surfaceLight,
                  labelStyle: AppTypography.labelMedium.copyWith(
                    color: isSelected
                        ? Colors.white
                        : context.colors.textSecondary,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  side: BorderSide(
                    color: isSelected
                        ? context.accentColor
                        : context.colors.surfaceBorder,
                    width: 1,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Color _hexToColor(String hex) {
    hex = hex.replaceFirst('#', '');
    if (hex.length == 6) {
      hex = 'FF$hex';
    }
    return Color(int.parse(hex, radix: 16));
  }

  Color _getContrastColor(Color color) {
    final luminance = color.computeLuminance();
    return luminance > 0.5 ? Colors.black : Colors.white;
  }

  Future<void> _saveItem() async {
    final nav = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    setState(() => _isSaving = true);

    try {
      String savedPath;

      // Only copy image if it's a new item (not editing)
      if (widget.existingItem == null) {
        // Copy image to app documents directory
        final appDir = await getApplicationDocumentsDirectory();
        final clothingDir = Directory('${appDir.path}/clothing');
        if (!await clothingDir.exists()) {
          await clothingDir.create(recursive: true);
        }

        final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        savedPath = '${clothingDir.path}/$fileName';
        await File(_imagePath).copy(savedPath);
      } else {
        // Use existing image path
        savedPath = widget.existingItem!.imagePath;
      }

      // Create or update clothing item
      final item = ClothingItem(
        id: widget.existingItem?.id,
        imagePath: savedPath,
        categoryIndex: _selectedCategory.index,
        dominantColor: _dominantColor,
        colors: _detectedColors,
        materialIndex: _selectedMaterial?.index,
        fitIndex: _selectedFit?.index,
        styleIndex: _selectedStyle?.index,
        accessoryTypeIndex: _selectedAccessoryType?.index,
        sizeIndex: _selectedSize?.index,
        numericSizeIndex: _selectedNumericSize?.index,
        footwearSizeIndex: _selectedFootwearSize?.index,
        footwearStyleIndex: _selectedFootwearStyle?.index,
        customMaterialName: _selectedMaterial == ClothingMaterial.other
            ? _customMaterialName
            : null,
        occasion: _selectedCategory.isEthnic ? _occasion : null,
        drapingStyle: _selectedCategory == ClothingCategory.saree
            ? _drapingStyle
            : null,
        patternIndex: _selectedPattern?.index,
        seasonIndices: _selectedSeasons.isNotEmpty
            ? _selectedSeasons.map((s) => s.index).toList()
            : null,
        brand: _brandText.isNotEmpty ? _brandText.trim() : null,
        notes: _notesText.isNotEmpty ? _notesText.trim() : null,
        wearCount: widget.existingItem?.wearCount ?? 0,
        laundryThreshold:
            widget.existingItem?.laundryThreshold ??
            AppConstants.defaultLaundryThreshold,
      );

      // Save to database
      await DatabaseService.saveClothingItem(item);

      // Analytics
      if (widget.existingItem == null) {
        await AnalyticsService.trackItemAdded(
          category: _selectedCategory,
          color: _dominantColor,
          source:
              'gallery', // ItemReviewScreen is always post-gallery/camera pick
        );
      } else {
        await AnalyticsService.trackItemEdited(
          category: _selectedCategory,
          changedFields: const [
            'category',
          ], // simplified; full diff not tracked
        );
      }

      if (!mounted) return;

      setState(() => _isSaving = false);

      final isNewItem = widget.existingItem == null;

      nav.pop();

      if (isNewItem) {
        scaffoldMessenger.clearSnackBars();
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.check_circle,
                  color: Colors.white,
                ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Awesome! New item added to your wardrobe. 👕'),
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
      } else {
        scaffoldMessenger.clearSnackBars();
        scaffoldMessenger.showSnackBar(
          const SnackBar(
            content: Text('Item updated successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }

      // Schedule callback for next microtask to ensure pop completes
      if (widget.onSave != null) {
        scheduleMicrotask(widget.onSave!);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        scaffoldMessenger.clearSnackBars();
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Error saving item: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}

// Crop Dialog Widget
class _CropDialog extends StatefulWidget {
  final Uint8List imageBytes;

  const _CropDialog({required this.imageBytes});

  @override
  State<_CropDialog> createState() => _CropDialogState();
}

class _CropDialogState extends State<_CropDialog> {
  final _cropController = CropController();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: Container(
        color: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                color: context.colors.surface,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cancel',
                        style: AppTypography.labelLarge.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ),
                    Text('Crop Item', style: AppTypography.titleMedium),
                    TextButton(
                      onPressed: () => _cropController.crop(),
                      child: Text(
                        'Done',
                        style: AppTypography.labelLarge.copyWith(
                          color: context.accentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Crop widget
              Expanded(
                child: Crop(
                  image: widget.imageBytes,
                  controller: _cropController,
                  onCropped: (result) {
                    // Handle CropResult - v2.0.0 returns CropSuccess or CropFailure
                    scheduleMicrotask(() {
                      if (context.mounted) {
                        if (result is CropSuccess) {
                          Navigator.of(context).pop(result.croppedImage);
                        } else if (result is CropFailure) {
                          Navigator.of(context).pop();
                        }
                      }
                    });
                  },
                  interactive: true, // Enable pinch/zoom/pan gestures
                  withCircleUi: false,
                  baseColor: Colors.black,
                  maskColor: Colors.black.withValues(alpha: 0.5),
                  cornerDotBuilder: (size, edgeAlignment) =>
                      DotControl(color: context.accentColor),
                  progressIndicator: Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        context.accentColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
