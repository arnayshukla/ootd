import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:crop_your_image/crop_your_image.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../services/database_service.dart';
import '../../../services/ml_service.dart';
import '../../wardrobe/screens/home_screen.dart';
import '../../wardrobe/screens/item_review_screen.dart';

class AddItemsScreen extends ConsumerStatefulWidget {
  final bool useFullBodyPhoto;

  const AddItemsScreen({super.key, this.useFullBodyPhoto = false});

  @override
  ConsumerState<AddItemsScreen> createState() => _AddItemsScreenState();
}

class _AddItemsScreenState extends ConsumerState<AddItemsScreen> {
  final ImagePicker _picker = ImagePicker();
  final List<String> _addedImagePaths = [];
  final Map<String, SegmentedItem> _segmentedItemData =
      {}; // Map path -> item data
  int?
  _initialDetectedCount; // Track initial ML detection count for full-body mode
  bool _isProcessing = false;

  // For full-body mode: only count saved items, not pending
  int get itemsCount => widget.useFullBodyPhoto
      ? DatabaseService.getClothingItemsCount()
      : DatabaseService.getClothingItemsCount() + _addedImagePaths.length;

  bool get canComplete => itemsCount >= AppConstants.minClothingItems;

  // Crop image helper
  Future<String?> _cropImage(String sourcePath) async {
    try {
      // Load image as bytes
      final imageFile = File(sourcePath);
      final imageBytes = await imageFile.readAsBytes();

      // Show crop dialog
      final croppedData = await showDialog<Uint8List>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _CropDialog(imageBytes: imageBytes),
      );

      if (croppedData != null) {
        // Save cropped image to temporary file
        final tempDir = Directory.systemTemp;
        final croppedPath =
            '${tempDir.path}/cropped_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await File(croppedPath).writeAsBytes(croppedData);
        return croppedPath;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> _checkOnboardingStatus() async {
    final profile = await DatabaseService.getUserProfile();
    return profile?.onboardingComplete ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.useFullBodyPhoto ? 'Full Body Photo' : 'Add Items'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (canComplete)
            TextButton(
              onPressed: _completeOnboarding,
              child: Text(
                'Done',
                style: AppTypography.labelLarge.copyWith(
                  color: AppColors.accent,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Progress indicator (only show during onboarding)
            FutureBuilder<bool>(
              future: _checkOnboardingStatus(),
              builder: (context, snapshot) {
                final isOnboarding = !(snapshot.data ?? false);
                if (!isOnboarding) return const SizedBox.shrink();

                // Only show progress for:
                // - Individual items mode: always show with target = 5
                // - Full-body mode: only after detection, with target = initial detected count
                final shouldShowProgress =
                    !widget.useFullBodyPhoto ||
                    (_initialDetectedCount != null &&
                        _initialDetectedCount! > 0);

                if (!shouldShowProgress) return const SizedBox.shrink();

                final targetCount = widget.useFullBodyPhoto
                    ? (_initialDetectedCount ?? AppConstants.minClothingItems)
                    : AppConstants.minClothingItems;

                return Container(
                  padding: const EdgeInsets.all(16),
                  color: AppColors.surface,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$itemsCount / $targetCount items added',
                              style: AppTypography.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (itemsCount / targetCount).clamp(
                                  0.0,
                                  1.0,
                                ),
                                backgroundColor: AppColors.surfaceLight,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  canComplete
                                      ? AppColors.success
                                      : AppColors.accent,
                                ),
                                minHeight: 6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canComplete) ...[
                        const SizedBox(width: 12),
                        Icon(Icons.check_circle, color: AppColors.success),
                      ],
                    ],
                  ),
                ).animate().fadeIn(duration: 300.ms);
              },
            ),

            // Content
            Expanded(
              child: widget.useFullBodyPhoto
                  ? _buildFullBodyContent()
                  : _buildIndividualItemsContent(),
            ),
          ],
        ),
      ),
      floatingActionButton: !widget.useFullBodyPhoto
          ? FloatingActionButton.extended(
                  onPressed: _isProcessing ? null : _addItem,
                  icon: const Icon(Icons.add_a_photo_rounded),
                  label: const Text('Add Item'),
                )
                .animate()
                .fadeIn(delay: 300.ms, duration: 400.ms)
                .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1))
          : null,
    );
  }

  Widget _buildIndividualItemsContent() {
    if (_addedImagePaths.isEmpty &&
        DatabaseService.getClothingItemsCount() == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.add_photo_alternate_outlined,
                size: 64,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 24),
            Text('No items yet', style: AppTypography.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Tap the button below to add your first item',
              style: AppTypography.bodyMedium,
            ),
          ],
        ).animate().fadeIn(duration: 400.ms),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: _addedImagePaths.length,
      itemBuilder: (context, index) {
        return _buildImageTile(_addedImagePaths[index], index);
      },
    );
  }

  Widget _buildImageTile(String path, int index) {
    return GestureDetector(
      onTap: () => _reviewItem(path, index),
      child:
          Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(path), fit: BoxFit.cover),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () => _removeItem(index),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.error.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .animate()
              .fadeIn(duration: 300.ms)
              .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1)),
    );
  }

  Widget _buildFullBodyContent() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: Icon(
                Icons.person_outline_rounded,
                size: 80,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'Upload a Full Body Photo',
              style: AppTypography.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(
              'Stand in front of a plain background wearing your favorite outfit. We\'ll detect and segment each clothing item.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium,
            ),
            const SizedBox(height: 32),
            // Info tip about auto-detection
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.symmetric(horizontal: 32),
              decoration: BoxDecoration(
                color: AppColors.info.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.info.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    color: AppColors.info,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tip: All clothing articles will be automatically detected from a full-body photo!',
                      style: TextStyle(color: AppColors.info, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickFullBodyImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _pickFullBodyImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ).animate().fadeIn(duration: 400.ms),
      ),
    );
  }

  Future<void> _addItem() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              Text('Add Clothing Item', style: AppTypography.headlineMedium),
              const SizedBox(height: 24),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppColors.accent,
                  ),
                ),
                title: const Text('Take Photo'),
                subtitle: const Text('Use camera to capture item'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: AppColors.accent,
                  ),
                ),
                title: const Text('Choose from Gallery'),
                subtitle: const Text('Select from your photos'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: AppConstants.maxImageWidth,
        maxHeight: AppConstants.maxImageHeight,
        imageQuality: AppConstants.imageQuality,
      );

      if (image != null) {
        // Crop the image
        final croppedPath = await _cropImage(image.path);
        if (croppedPath != null && mounted) {
          setState(() {
            _addedImagePaths.add(croppedPath);
          });

          // Navigate to review screen
          _reviewItem(croppedPath, _addedImagePaths.length - 1);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error picking image: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _pickFullBodyImage(ImageSource source) async {
    try {
      setState(() => _isProcessing = true);

      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: AppConstants.maxImageWidth,
        maxHeight: AppConstants.maxImageHeight,
        imageQuality: AppConstants.imageQuality,
      );

      if (image != null && mounted) {
        // Crop the image first
        final croppedPath = await _cropImage(image.path);
        if (croppedPath == null || !mounted) {
          setState(() => _isProcessing = false);
          return;
        }

        // Show processing dialog
        _showProcessingDialog();

        // Initialize ML service if needed
        if (!MlService.isInitialized) {
          await MlService.init();
        }

        // Segment the cropped full body photo
        final segmentedItems = await MlService.segmentFullBodyPhoto(
          croppedPath,
        );

        // Close processing dialog
        if (mounted) Navigator.of(context).pop();

        if (segmentedItems.isNotEmpty) {
          print('DEBUG: Segmented ${segmentedItems.length} items');

          setState(() {
            // Track initial detection count for progress display
            _initialDetectedCount = segmentedItems.length;
          });

          // Add segmented items for review
          for (var i = 0; i < segmentedItems.length; i++) {
            final item = segmentedItems[i];
            print(
              'DEBUG: Adding item $i: ${item.suggestedCategory.label} at ${item.imagePath}',
            );
            setState(() {
              _addedImagePaths.add(item.imagePath);
              _segmentedItemData[item.imagePath] = item; // Store the item data
            });
          }

          print('DEBUG: Total paths in list: ${_addedImagePaths.length}');

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Found ${segmentedItems.length} clothing item(s)! Tap to review.',
                ),
                backgroundColor: AppColors.success,
              ),
            );

            // Navigate to review first segmented item
            if (segmentedItems.isNotEmpty) {
              _reviewItemWithSuggestion(
                segmentedItems.first.imagePath,
                0,
                segmentedItems.first.suggestedCategory,
                segmentedItems.first.dominantColor,
                autoAdvanceToNext: true, // Auto-advance through all items
              );
            }
          }
        } else {
          // Fallback: add original image if segmentation fails
          setState(() {
            _addedImagePaths.add(image.path);
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not detect clothing. Added for manual review.',
                ),
                backgroundColor: AppColors.warning,
              ),
            );
          }
        }
      }
    } catch (e) {
      // Close processing dialog if open
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showProcessingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text('Analyzing your outfit...', style: AppTypography.titleMedium),
            const SizedBox(height: 8),
            Text(
              'AI is detecting and segmenting clothing items',
              style: AppTypography.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _reviewItemWithSuggestion(
    String path,
    int index,
    ClothingCategory suggestedCategory,
    String? suggestedColor, {
    bool autoAdvanceToNext = false,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ItemReviewScreen(
          imagePath: path,
          suggestedCategory: suggestedCategory,
          suggestedColor: suggestedColor,
          onSave: () {
            if (!mounted) {
              return;
            }

            setState(() {
              _addedImagePaths.remove(path); // Remove by path, not index
            });

            // Auto-advance: check if there are more items to review
            if (autoAdvanceToNext) {
              if (_addedImagePaths.isNotEmpty) {
                // Navigate to next item
                _reviewNextItemRecursive();
              } else {
                // All items done - navigate to home/wardrobe
                _finishAndNavigateToWardrobe();
              }
            }
          },
          onDiscard: autoAdvanceToNext
              ? () {
                  if (!mounted) return;

                  setState(() {
                    _addedImagePaths.remove(path); // Remove by path
                  });

                  // Auto-advance to next item or finish
                  if (_addedImagePaths.isNotEmpty) {
                    _reviewNextItemRecursive();
                  } else {
                    _finishAndNavigateToWardrobe();
                  }
                }
              : null,
        ),
      ),
    );
  }

  // Helper to continue reviewing items recursively
  void _reviewNextItemRecursive() {
    if (_addedImagePaths.isEmpty) {
      return;
    }

    final nextPath = _addedImagePaths.first;
    final itemData = _segmentedItemData[nextPath];

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ItemReviewScreen(
          imagePath: nextPath,
          suggestedCategory:
              itemData?.suggestedCategory ?? ClothingCategory.tshirt,
          suggestedColor: itemData?.dominantColor,
          onSave: () {
            if (!mounted) return;

            setState(() {
              _addedImagePaths.removeAt(0);
            });

            if (_addedImagePaths.isNotEmpty) {
              _reviewNextItemRecursive();
            } else {
              _finishAndNavigateToWardrobe();
            }
          },
          onDiscard: () {
            if (!mounted) return;

            setState(() {
              _addedImagePaths.removeAt(0);
            });

            if (_addedImagePaths.isNotEmpty) {
              _reviewNextItemRecursive();
            } else {
              _finishAndNavigateToWardrobe();
            }
          },
        ),
      ),
    );
  }

  void _finishAndNavigateToWardrobe() async {
    // Mark onboarding as complete if this was part of onboarding
    final isOnboarding = await _checkOnboardingStatus();
    if (!isOnboarding) {
      final profile = await DatabaseService.getUserProfile();
      if (profile != null) {
        await DatabaseService.saveUserProfile(
          profile.copyWith(onboardingComplete: true),
        );
      }
    }

    if (mounted) {
      // Navigate to home screen with wardrobe tab selected
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const HomeScreen(initialTab: 0), // 0 = Wardrobe tab
        ),
        (route) => false, // Remove all previous routes
      );
    }
  }

  void _reviewItem(String path, int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ItemReviewScreen(
          imagePath: path,
          onSave: () {
            // Item saved, remove from pending list
            setState(() {
              if (index < _addedImagePaths.length) {
                _addedImagePaths.removeAt(index);
              }
            });
          },
        ),
      ),
    );
  }

  void _removeItem(int index) {
    setState(() {
      _addedImagePaths.removeAt(index);
    });
  }

  Future<void> _completeOnboarding() async {
    final profile = await DatabaseService.getUserProfile();
    if (profile != null) {
      profile.onboardingComplete = true;
      await DatabaseService.saveUserProfile(profile);
    }

    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const HomeScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 400),
        ),
        (route) => false,
      );
    }
  }
}

// Crop Dialog Widget (shared implementation)
class _CropDialog extends StatefulWidget {
  final Uint8List imageBytes;

  const _CropDialog({required this.imageBytes});

  @override
  State<_CropDialog> createState() => _CropDialogState();
}

class _CropDialogState extends State<_CropDialog> {
  final _cropController = CropController();

  @override
  void dispose() {
    super.dispose();
  }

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

              // Bottom toolbar
              Container(
                padding: const EdgeInsets.all(16),
                color: AppColors.surface,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Rotate button (disabled - gestures handle rotation)
                    IconButton(
                      onPressed: null,
                      icon: const Icon(Icons.rotate_right),
                      iconSize: 32,
                      color: AppColors.accent,
                      tooltip: 'Rotate',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
