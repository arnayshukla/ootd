import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../services/database_service.dart';
import '../../../services/llm_outfit_service.dart';
import '../../../services/outfit_image_generator.dart';
import 'package:share_plus/share_plus.dart';
import '../../onboarding/screens/add_items_screen.dart';
import '../../../core/config/api_config.dart';

class OutfitScreen extends ConsumerStatefulWidget {
  const OutfitScreen({super.key});

  @override
  ConsumerState<OutfitScreen> createState() => _OutfitScreenState();
}

class _OutfitScreenState extends ConsumerState<OutfitScreen> {
  OccasionType _selectedOccasion = OccasionType.casual;
  TimeOfDayType _selectedTime = TimeOfDayType.morning;
  List<ClothingItem> _suggestedItems = [];
  bool _isGenerating = false;
  String? _aiReasoning; // AI explanation for outfit choice

  @override
  Widget build(BuildContext context) {
    final savedOutfits = DatabaseService.getAllOutfits();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Generate New Outfit Section
          _buildGenerateSection(),

          const SizedBox(height: 24),

          // Quick Suggestions
          Text('Quick Picks', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 100,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: OccasionType.values.take(6).map((occasion) {
                return _buildQuickPickCard(occasion);
              }).toList(),
            ),
          ),

          const SizedBox(height: 24),

          // Saved Outfits
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Saved Outfits', style: AppTypography.headlineMedium),
              Text(
                '${savedOutfits.length} outfits',
                style: AppTypography.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (savedOutfits.isEmpty)
            _buildEmptyOutfits()
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: savedOutfits.length,
              itemBuilder: (context, index) {
                return _buildOutfitCard(savedOutfits[index]);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildGenerateSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.accent.withValues(alpha: 0.2),
            AppColors.accentDark.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.accent),
              const SizedBox(width: 8),
              Text('Generate Outfit', style: AppTypography.headlineMedium),
            ],
          ),
          const SizedBox(height: 16),

          // Occasion Selection
          Text('Occasion', style: AppTypography.labelMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: OccasionType.values.map((occasion) {
              final isSelected = _selectedOccasion == occasion;
              return ChoiceChip(
                label: Text(occasion.label),
                selected: isSelected,
                onSelected: (_) => setState(() => _selectedOccasion = occasion),
                selectedColor: AppColors.accent,
                backgroundColor: AppColors.surface,
                labelStyle: AppTypography.labelMedium.copyWith(
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          // Time of Day
          Text('Time of Day', style: AppTypography.labelMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: TimeOfDayType.values.map((time) {
              final isSelected = _selectedTime == time;
              return ChoiceChip(
                label: Text(time.label),
                selected: isSelected,
                onSelected: (_) => setState(() => _selectedTime = time),
                selectedColor: AppColors.accent,
                backgroundColor: AppColors.surface,
                labelStyle: AppTypography.labelMedium.copyWith(
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          // Generate Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isGenerating ? null : _generateOutfit,
              icon: _isGenerating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(_isGenerating ? 'Generating...' : 'Generate Outfit'),
            ),
          ),

          // Suggested Items Preview
          if (_suggestedItems.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Divider(color: AppColors.surfaceBorder),
            const SizedBox(height: 16),
            Text('Suggested Items', style: AppTypography.labelLarge),
            const SizedBox(height: 12),
            SizedBox(
              height: 100,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _suggestedItems.length,
                itemBuilder: (context, index) {
                  final item = _suggestedItems[index];
                  return Container(
                    width: 80,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.surfaceBorder),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.file(
                        File(item.imagePath),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: AppColors.surface,
                          child: const Icon(Icons.broken_image),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // AI Reasoning Display
            if (_aiReasoning != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.accent.withValues(alpha: 0.1),
                      AppColors.accentDark.withValues(alpha: 0.05),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.accent.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.auto_awesome, color: AppColors.accent, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI Stylist Says',
                            style: AppTypography.labelLarge.copyWith(
                              color: AppColors.accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(_aiReasoning!, style: AppTypography.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _suggestedItems = []),
                    child: const Text('Regenerate'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saveOutfit,
                    child: const Text('Save Outfit'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ).animate().fadeIn(duration: 400.ms);
  }

  Widget _buildQuickPickCard(OccasionType occasion) {
    final icons = {
      OccasionType.casual: Icons.weekend,
      OccasionType.work: Icons.work,
      OccasionType.formal: Icons.diamond,
      OccasionType.date: Icons.favorite,
      OccasionType.party: Icons.celebration,
      OccasionType.brunch: Icons.brunch_dining,
    };

    return GestureDetector(
      onTap: () {
        setState(() => _selectedOccasion = occasion);
        _generateOutfit();
      },
      child: Container(
        width: 100,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icons[occasion] ?? Icons.style,
              color: AppColors.accent,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              occasion.label.split(' ').first,
              style: AppTypography.labelMedium,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOutfitCard(Outfit outfit) {
    final items = outfit.itemIds
        .map((id) => DatabaseService.getClothingItem(id))
        .where((item) => item != null)
        .cast<ClothingItem>()
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (outfit.isFavorite)
                Icon(Icons.favorite, color: AppColors.error, size: 18),
              Expanded(
                child: Text(
                  outfit.name ?? outfit.occasion.label,
                  style: AppTypography.titleMedium,
                ),
              ),
              Text('Worn ${outfit.wearCount}x', style: AppTypography.bodySmall),
              const SizedBox(width: 8),
              // Share button
              IconButton(
                icon: const Icon(Icons.share_outlined, size: 20),
                color: AppColors.accent,
                onPressed: () => _shareOutfit(outfit),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 8),
              // Delete button
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _deleteOutfit(outfit),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 60,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return Container(
                  width: 60,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.surfaceBorder),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.file(File(item.imagePath), fit: BoxFit.cover),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  outfit.occasion.label,
                  style: AppTypography.bodySmall,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  outfit.timeOfDay.label,
                  style: AppTypography.bodySmall,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _wearOutfit(outfit),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Wear'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyOutfits() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        children: [
          Icon(Icons.style_outlined, size: 48, color: AppColors.textTertiary),
          const SizedBox(height: 16),
          Text('No saved outfits yet', style: AppTypography.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Generate and save outfits to access them quickly',
            style: AppTypography.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _generateOutfit() async {
    setState(() {
      _isGenerating = true;
      _aiReasoning = null; // Clear previous reasoning
    });

    try {
      // Get available items
      final availableItems = DatabaseService.getAvailableItems();

      if (availableItems.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No available items! Add clothes to your wardrobe first.',
            ),
            backgroundColor: AppColors.warning,
          ),
        );
        return;
      }

      if (availableItems.length < 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You need at least 3 clothing items in your wardrobe to generate outfits.\n'
              'Current: ${availableItems.length} item${availableItems.length == 1 ? '' : 's'}. '
              'Add ${3 - availableItems.length} more!',
            ),
            backgroundColor: AppColors.error,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Add Items',
              textColor: Colors.white,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AddItemsScreen()),
                );
              },
            ),
          ),
        );
        return;
      }

      // Try LLM-based generation if API is configured
      if (ApiConfig.isConfigured) {
        try {
          print('Using AI outfit generation...');

          // Get user profile for BMI
          final profile = await DatabaseService.getUserProfile();

          // Call LLM service
          final llmOutfits = await LLMOutfitService.generateOutfits(
            occasion: _selectedOccasion.label,
            wardrobe: availableItems,
            bmi: profile?.bmi,
            height: profile?.height, // Pass height in cm
            weight: profile?.weight, // Pass weight in kg
            gender: profile?.gender?.label, // Pass gender
            timeOfDay: _selectedTime.label, // Pass user-selected time
          );

          if (llmOutfits.isNotEmpty) {
            // Use first suggestion
            final suggestion = llmOutfits[0];
            final items = suggestion['items'] as List<ClothingItem>;
            final reasoning = suggestion['reasoning'] as String;

            setState(() {
              _suggestedItems = items;
              _aiReasoning = reasoning;
            });
            return; // Success! Exit early
          }
        } catch (e) {
          print('LLM generation failed: $e');
          // Fall through to rule-based generation
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  '📡 Internet required for AI suggestions.\nUsing basic outfit generation.',
                ),
                backgroundColor: AppColors.warning.withValues(alpha: 0.9),
                duration: const Duration(seconds: 3),
              ),
            );
          }
        }
      }

      // Fallback: Rule-based generation
      print('Using rule-based outfit generation...');
      final List<ClothingItem> outfit = [];

      // Helper to add one item from a category group
      void addFromGroup(bool Function(ClothingCategory) groupCheck) {
        final groupItems = availableItems
            .where((item) => groupCheck(item.category))
            .toList();

        if (groupItems.isNotEmpty) {
          // Filter by style if possible
          var styledItems = groupItems.where((item) {
            if (_selectedOccasion == OccasionType.formal) {
              return item.style == StyleType.formal ||
                  item.style == StyleType.smart;
            } else if (_selectedOccasion == OccasionType.casual) {
              return item.style == StyleType.casual || item.style == null;
            }
            return true;
          }).toList();

          if (styledItems.isEmpty) styledItems = groupItems;

          // Random selection from filtered items
          styledItems.shuffle();
          outfit.add(styledItems.first);
        }
      }

      // Try to build a complete outfit: top + bottom + footwear
      addFromGroup((cat) => cat.isTop);
      addFromGroup((cat) => cat.isBottom);
      addFromGroup((cat) => cat.isFootwear);

      // Optionally add accessory
      final accessories = availableItems
          .where((item) => item.category.isAccessory)
          .toList();
      if (accessories.isNotEmpty) {
        accessories.shuffle();
        outfit.add(accessories.first);
      }

      setState(() {
        _suggestedItems = outfit;
        _aiReasoning = null; // No AI for rule-based
      });
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  Future<void> _saveOutfit() async {
    if (_suggestedItems.isEmpty) return;

    final outfit = Outfit(
      itemIds: _suggestedItems.map((item) => item.id).toList(),
      occasionIndex: _selectedOccasion.index,
      timeOfDayIndex: _selectedTime.index,
      aiGenerated: _aiReasoning != null, // Mark if AI-generated
      aiReasoning: _aiReasoning, // Store AI explanation
    );

    await DatabaseService.saveOutfit(outfit);

    setState(() {
      _suggestedItems = [];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Outfit saved!'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<void> _wearOutfit(Outfit outfit) async {
    // Update outfit wear count
    outfit.wear();

    // Update each item's wear count
    for (final itemId in outfit.itemIds) {
      final item = DatabaseService.getClothingItem(itemId);
      item?.incrementWearCount();
    }

    setState(() {});

    // Show confirmation scoped to this screen only
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar(); // Clear any existing
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Outfit marked as worn!'),
          backgroundColor: AppColors.success,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _shareOutfit(Outfit outfit) async {
    try {
      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Generating outfit image...'),
          duration: Duration(seconds: 2),
        ),
      );

      // Generate outfit image
      final imageFile = await OutfitImageGenerator.generateOutfitImage(outfit);

      if (imageFile != null && mounted) {
        // Share the image with position for iOS
        final box = context.findRenderObject() as RenderBox?;
        await Share.shareXFiles(
          [XFile(imageFile.path)],
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to generate outfit image'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error sharing outfit: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _deleteOutfit(Outfit outfit) async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Outfit?'),
        content: Text(
          'Are you sure you want to delete "${outfit.name ?? outfit.occasion.label}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await DatabaseService.deleteOutfit(outfit.id);
      // Trigger rebuild to refresh the outfit list
      setState(() {});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Outfit deleted'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }
}
