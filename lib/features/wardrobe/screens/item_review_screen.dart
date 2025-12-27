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
import '../../../models/clothing_item.dart';
import '../../../services/database_service.dart';
import '../../../services/color_service.dart';

class ItemReviewScreen extends ConsumerStatefulWidget {
  final String imagePath;
  final VoidCallback? onSave;
  final VoidCallback? onDiscard; // Optional discard callback for full-body mode
  final ClothingItem? existingItem; // For editing existing items
  final ClothingCategory? suggestedCategory; // AI-suggested category
  final String? suggestedColor; // AI-suggested dominant color

  const ItemReviewScreen({
    super.key,
    required this.imagePath,
    this.onSave,
    this.onDiscard,
    this.existingItem,
    this.suggestedCategory,
    this.suggestedColor,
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
  final _brandController = TextEditingController();
  final _notesController = TextEditingController();

  String? _dominantColor;
  String? _customMaterialName;
  String? _occasion; // For ethnic wear
  String? _drapingStyle; // For sarees
  Pattern? _selectedPattern; // Pattern selection
  List<Season> _selectedSeasons = []; // Multiple seasons can be selected
  List<String> _detectedColors = [];
  bool _isAnalyzing = true;
  bool _isSaving = false;
  late String _imagePath; // Track current image path (mutable for cropping)

  @override
  void initState() {
    super.initState();
    _imagePath = widget.imagePath; // Initialize with original path
    if (widget.existingItem != null) {
      _selectedCategory = widget.existingItem!.category;
      _selectedMaterial = widget.existingItem!.material;
      _selectedFit = widget.existingItem!.fit;
      _selectedStyle = widget.existingItem!.style;
      _selectedAccessoryType = widget.existingItem!.accessoryType;
      _selectedSize = widget.existingItem!.size;
      _selectedNumericSize = widget.existingItem!.numericSize;
      _selectedFootwearSize = widget.existingItem!.footwearSize;
      _brandController.text = widget.existingItem!.brand ?? '';
      _notesController.text = widget.existingItem!.notes ?? '';
      _dominantColor = widget.existingItem!.dominantColor;
      _detectedColors = widget.existingItem!.colors ?? [];
      _customMaterialName = widget.existingItem!.customMaterialName;
      _occasion = widget.existingItem!.occasion;
      _drapingStyle = widget.existingItem!.drapingStyle;
      _selectedPattern = widget.existingItem!.pattern;
      _selectedSeasons = widget.existingItem!.seasons;
      _isAnalyzing = false;
    } else {
      // Use AI suggestions if available
      _selectedCategory = widget.suggestedCategory ?? ClothingCategory.tshirt;
      if (widget.suggestedColor != null) {
        _dominantColor = widget.suggestedColor;
        _detectedColors = [widget.suggestedColor!];
      }
      _analyzeImage();
    }
  }

  @override
  void dispose() {
    _brandController.dispose();
    _notesController.dispose();
    super.dispose();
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
        : AppColors.accent;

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
                    '#${pickerColor.value.toRadixString(16).substring(2).toUpperCase()}';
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error cropping image: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Item'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        actions: [
          // Skip button (only show if onDiscard callback exists)
          if (widget.onDiscard != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onDiscard?.call();
              },
              child: const Text('Skip'),
            ),
          // Save button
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
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                children: [
                  // Image container
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.surfaceBorder),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.accent.withOpacity(0.95),
                            AppColors.accentLight.withOpacity(0.85),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: Colors.white,
                            size: 18,
                          ),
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
                      color: AppColors.surface.withOpacity(0.9),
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
                              Icon(
                                Icons.crop,
                                color: AppColors.accent,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Crop',
                                style: AppTypography.labelMedium.copyWith(
                                  color: AppColors.textPrimary,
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
            ).animate().fadeIn(duration: 300.ms),

            const SizedBox(height: 24),

            // Detected Colors
            if (_isAnalyzing)
              _buildLoadingSection('Analyzing colors...')
            else if (_detectedColors.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildColorSection(),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _showColorPicker,
                    icon: const Icon(Icons.palette, size: 20),
                    label: const Text('Pick Custom Color'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 24),

            // Category Selection
            _buildSectionTitle('Category'),
            const SizedBox(height: 12),
            _buildCategorySelector(),

            const SizedBox(height: 24),

            // Material Selection
            _buildSectionTitle('Material'),
            const SizedBox(height: 12),
            _buildChipSelector<ClothingMaterial>(
              values: ClothingMaterial.values,
              selected: _selectedMaterial,
              labelBuilder: (m) => m.label,
              onSelected: (m) => setState(() => _selectedMaterial = m),
            ),

            // Custom Material Field (when Other is selected)
            if (_selectedMaterial == ClothingMaterial.other)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: TextFormField(
                  initialValue: _customMaterialName,
                  decoration: const InputDecoration(
                    labelText: 'Specify Material',
                    hintText: 'e.g., Velvet, Suede, Nylon',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) =>
                      setState(() => _customMaterialName = value),
                  style: AppTypography.bodyLarge,
                ),
              ),

            const SizedBox(height: 24),

            // Pattern Selection
            _buildSectionTitle('Pattern'),
            const SizedBox(height: 12),
            _buildChipSelector<Pattern>(
              values: Pattern.values,
              selected: _selectedPattern,
              labelBuilder: (p) => p.label,
              onSelected: (p) => setState(() => _selectedPattern = p),
            ),

            const SizedBox(height: 24),

            // Season Selection (multiple)
            _buildSectionTitle('Season'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: Season.values.map((season) {
                final isSelected = _selectedSeasons.contains(season);
                return ChoiceChip(
                  label: Text(season.label),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() {
                      if (isSelected) {
                        _selectedSeasons.remove(season);
                      } else {
                        _selectedSeasons.add(season);
                      }
                    });
                  },
                  selectedColor: AppColors.accent,
                  backgroundColor: AppColors.surface,
                  labelStyle: AppTypography.bodyMedium.copyWith(
                    color: isSelected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 24),

            const SizedBox(height: 24),

            // Ethnic Wear: Occasion (for all ethnic items)
            if (_selectedCategory.isEthnic) ...[
              _buildSectionTitle('Occasion (Optional)'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['Daily', 'Casual', 'Festival', 'Wedding', 'Formal']
                    .map((occasion) {
                      final isSelected = _occasion == occasion;
                      return ChoiceChip(
                        label: Text(occasion),
                        selected: isSelected,
                        onSelected: (_) => setState(
                          () => _occasion = isSelected ? null : occasion,
                        ),
                        selectedColor: AppColors.accent,
                        backgroundColor: AppColors.surface,
                      );
                    })
                    .toList(),
              ),
              const SizedBox(height: 24),
            ],

            // Ethnic Wear: Draping Style (for sarees only)
            if (_selectedCategory == ClothingCategory.saree) ...[
              _buildSectionTitle('Draping Style (Optional)'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    [
                      'Nivi',
                      'Bengali',
                      'Gujarati',
                      'Maharashtrian',
                      'Other',
                    ].map((style) {
                      final isSelected = _drapingStyle == style;
                      return ChoiceChip(
                        label: Text(style),
                        selected: isSelected,
                        onSelected: (_) => setState(
                          () => _drapingStyle = isSelected ? null : style,
                        ),
                        selectedColor: AppColors.accent,
                        backgroundColor: AppColors.surface,
                      );
                    }).toList(),
              ),
              const SizedBox(height: 24),
            ],

            // Fit Selection
            _buildSectionTitle('Fit'),
            const SizedBox(height: 12),
            _buildChipSelector<FitType>(
              values: FitType.values,
              selected: _selectedFit,
              labelBuilder: (f) => f.label,
              onSelected: (f) => setState(() => _selectedFit = f),
            ),

            const SizedBox(height: 24),

            // Style Selection
            _buildSectionTitle('Style'),
            const SizedBox(height: 12),
            _buildChipSelector<StyleType>(
              values: StyleType.values,
              selected: _selectedStyle,
              labelBuilder: (s) => s.label,
              onSelected: (s) => setState(() => _selectedStyle = s),
            ),

            const SizedBox(height: 24),

            // Accessory Type (for all accessories)
            if (_selectedCategory.isAccessory) ...[
              _buildSectionTitle('Accessory Type'),
              const SizedBox(height: 12),
              _buildChipSelector<AccessoryType>(
                values: AccessoryType.values,
                selected: _selectedAccessoryType,
                labelBuilder: (a) => a.label,
                onSelected: (a) => setState(() => _selectedAccessoryType = a),
              ),
              const SizedBox(height: 24),
            ],

            // Size Selection (letter sizes for tops, dresses, outerwear)
            if (_selectedCategory.isTop ||
                _selectedCategory.isFullBody ||
                _selectedCategory.isOuterwear) ...[
              _buildSectionTitle('Size (Optional)'),
              const SizedBox(height: 12),
              _buildChipSelector<ClothingSize>(
                values: ClothingSize.values,
                selected: _selectedSize,
                labelBuilder: (s) => s.label,
                onSelected: (s) => setState(() => _selectedSize = s),
              ),
              const SizedBox(height: 24),
            ],

            // Numeric Size (for bottoms)
            if (_selectedCategory.isBottom) ...[
              _buildSectionTitle('Size (Optional)'),
              const SizedBox(height: 12),
              _buildChipSelector<NumericSize>(
                values: NumericSize.values,
                selected: _selectedNumericSize,
                labelBuilder: (n) => n.label,
                onSelected: (n) => setState(() => _selectedNumericSize = n),
              ),
              const SizedBox(height: 24),
            ],

            // Footwear size (for all footwear)
            if (_selectedCategory.isFootwear) ...[
              _buildSectionTitle('Shoe Size'),
              const SizedBox(height: 12),
              _buildChipSelector<FootwearSize>(
                values: FootwearSize.values,
                selected: _selectedFootwearSize,
                labelBuilder: (s) => s.label,
                onSelected: (s) => setState(() => _selectedFootwearSize = s),
              ),
              const SizedBox(height: 24),
            ],

            // Footwear style (for all footwear)
            if (_selectedCategory.isFootwear) ...[
              _buildSectionTitle('Footwear Style'),
              const SizedBox(height: 12),
              _buildChipSelector<FootwearStyle>(
                values: FootwearStyle.values,
                selected: _selectedFootwearStyle,
                labelBuilder: (s) => s.label,
                onSelected: (s) => setState(() => _selectedFootwearStyle = s),
              ),
              const SizedBox(height: 24),
            ],

            // Brand
            _buildSectionTitle('Brand (Optional)'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _brandController,
              style: AppTypography.bodyLarge,
              decoration: const InputDecoration(
                hintText: 'e.g., Nike, Zara, H&M',
                prefixIcon: Icon(
                  Icons.sell_outlined,
                  color: AppColors.textTertiary,
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Notes
            _buildSectionTitle('Notes (Optional)'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              style: AppTypography.bodyLarge,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Any additional notes...',
              ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingSection(String text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Detected Colors'),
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
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.accent
                        : AppColors.surfaceBorder,
                    width: isSelected ? 3 : 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.accent.withValues(alpha: 0.3),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
                child: isSelected
                    ? const Icon(Icons.check, color: Colors.white, size: 20)
                    : null,
              ),
            );
          }).toList(),
        ),
      ],
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: AppTypography.labelLarge);
  }

  Widget _buildCategorySelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: ClothingCategory.values.map((category) {
        final isSelected = _selectedCategory == category;
        return ChoiceChip(
          label: Text(category.label),
          selected: isSelected,
          onSelected: (_) => setState(() => _selectedCategory = category),
          selectedColor: AppColors.accent,
          backgroundColor: AppColors.surface,
          labelStyle: AppTypography.labelMedium.copyWith(
            color: isSelected ? Colors.white : AppColors.textPrimary,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildChipSelector<T>({
    required List<T> values,
    required T? selected,
    required String Function(T) labelBuilder,
    required void Function(T?) onSelected,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: values.map((value) {
        final isSelected = selected == value;
        return ChoiceChip(
          label: Text(labelBuilder(value)),
          selected: isSelected,
          onSelected: (sel) => onSelected(sel ? value : null),
          selectedColor: AppColors.accent,
          backgroundColor: AppColors.surface,
          labelStyle: AppTypography.labelMedium.copyWith(
            color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        );
      }).toList(),
    );
  }

  Color _hexToColor(String hex) {
    hex = hex.replaceFirst('#', '');
    if (hex.length == 6) {
      hex = 'FF$hex';
    }
    return Color(int.parse(hex, radix: 16));
  }

  Future<void> _saveItem() async {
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
        brand: _brandController.text.isNotEmpty
            ? _brandController.text.trim()
            : null,
        notes: _notesController.text.isNotEmpty
            ? _notesController.text.trim()
            : null,
        wearCount: widget.existingItem?.wearCount ?? 0,
        laundryThreshold:
            widget.existingItem?.laundryThreshold ??
            AppConstants.defaultLaundryThreshold,
      );

      // Save to database
      await DatabaseService.saveClothingItem(item);

      if (mounted) {
        setState(() => _isSaving = false);
        Navigator.of(context).pop();
      }

      // Schedule callback for next microtask to ensure pop completes
      if (widget.onSave != null) {
        scheduleMicrotask(widget.onSave!);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving item: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        // _isSaving is already set to false in try/catch blocks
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
                color: AppColors.surface,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cancel',
                        style: AppTypography.labelLarge.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Text('Crop Item', style: AppTypography.titleMedium),
                    TextButton(
                      onPressed: () => _cropController.crop(),
                      child: Text(
                        'Done',
                        style: AppTypography.labelLarge.copyWith(
                          color: AppColors.accent,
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
                  maskColor: Colors.black.withOpacity(0.5),
                  cornerDotBuilder: (size, edgeAlignment) =>
                      const DotControl(color: AppColors.accent),
                  progressIndicator: const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.accent,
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
