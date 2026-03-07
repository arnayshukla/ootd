import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/expandable_chip_section.dart';
import '../../../core/config/api_config.dart';
import '../../../models/clothing_item.dart';
import '../../../services/database_service.dart';
import '../../../services/llm_outfit_service.dart';
import '../../onboarding/screens/wardrobe_setup_screen.dart';
import 'outfit_results_screen.dart';

/// Full-screen form for configuring and generating AI outfits.
/// Replaces the old _GenerateOutfitSheet bottom sheet.
class GenerateOutfitScreen extends ConsumerStatefulWidget {
  const GenerateOutfitScreen({super.key});

  @override
  ConsumerState<GenerateOutfitScreen> createState() =>
      _GenerateOutfitScreenState();
}

class _GenerateOutfitScreenState extends ConsumerState<GenerateOutfitScreen> {
  OccasionType _selectedOccasion = OccasionType.casual;
  TimeOfDayType _selectedTime = TimeOfDayType.morning;
  bool _isGenerating = false;
  String _customInstructions = '';

  Future<void> _generateOutfit() async {
    setState(() => _isGenerating = true);

    try {
      final availableItems = DatabaseService.getAvailableItems();

      if (availableItems.isEmpty) {
        if (mounted) {
          context.showSnackBarNow(
            const SnackBar(
              content: Text(
                'No available items! Add clothes to your wardrobe first.',
              ),
              backgroundColor: AppColors.warning,
            ),
          );
        }
        return;
      }

      if (availableItems.length < 2) {
        if (mounted) {
          context.showSnackBarNow(
            SnackBar(
              content: Text(
                'You need at least 2 clothing items. Current: ${availableItems.length}.',
              ),
              backgroundColor: AppColors.error,
              action: SnackBarAction(
                label: 'Add Items',
                textColor: Colors.white,
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const WardrobeSetupScreen(),
                    ),
                  );
                },
              ),
            ),
          );
        }
        return;
      }

      // Try LLM-based generation
      if (ApiConfig.isConfigured) {
        debugPrint('Using AI outfit generation...');

        final profile = await DatabaseService.getUserProfile();

        final llmOutfits = await LLMOutfitService.generateOutfits(
          occasion: _selectedOccasion.label,
          wardrobe: availableItems,
          bmi: profile?.bmi,
          height: profile?.height,
          weight: profile?.weight,
          gender: profile?.gender?.label,
          timeOfDay: _selectedTime.label,
          age: (profile?.age ?? 0) > 0 ? profile!.age : null,
          customInstructions: _customInstructions.trim().isNotEmpty
              ? _customInstructions.trim()
              : null,
        );

        if (llmOutfits.isNotEmpty && mounted) {
          // Navigate to results screen, then auto-pop generate screen on return
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OutfitResultsScreen(
                outfits: llmOutfits,
                occasion: _selectedOccasion,
                timeOfDay: _selectedTime,
              ),
            ),
          );
          // When results screen pops back, pop this screen too so
          // OutfitScreen's .then() fires and the grid refreshes.
          if (mounted && result != 'regenerate') {
            Navigator.of(context).pop();
          }
          return;
        }
      }

      // Fallback: Rule-based generation
      if (!ApiConfig.isConfigured || true) {
        debugPrint('Using rule-based outfit generation...');
        final List<ClothingItem> outfit = [];

        void addFromGroup(bool Function(ClothingCategory) groupCheck) {
          final groupItems = availableItems
              .where((item) => groupCheck(item.category))
              .toList();
          if (groupItems.isNotEmpty) {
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
            styledItems.shuffle();
            outfit.add(styledItems.first);
          }
        }

        addFromGroup((cat) => cat.isTop);
        addFromGroup((cat) => cat.isBottom);
        addFromGroup((cat) => cat.isFootwear);

        final accessories = availableItems
            .where((item) => item.category.isAccessory)
            .toList();
        if (accessories.isNotEmpty) {
          accessories.shuffle();
          outfit.add(accessories.first);
        }

        // Validate fallback completeness: need >= 2 items AND a top/full-body/ethnic piece
        final fallbackHasTop = outfit.any((i) => i.category.isTop);
        final fallbackHasFullBody = outfit.any((i) => i.category.isFullBody);
        final fallbackHasEthnic = outfit.any((i) => i.category.isEthnic);
        final fallbackIsComplete =
            outfit.length >= 2 &&
            (fallbackHasTop || fallbackHasFullBody || fallbackHasEthnic);

        if (fallbackIsComplete && mounted) {
          // Wrap in same format as LLM results
          final fallbackResult = <Map<String, dynamic>>[
            {
              'name': '${_selectedOccasion.label} Outfit',
              'items': outfit,
              'reasoning': '',
              'formula': null,
              'rank': 1,
              'occasionFit': null,
              'silhouetteLogic': null,
              'colorLogic': null,
              'comfortPracticality': null,
            },
          ];

          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => OutfitResultsScreen(
                outfits: fallbackResult,
                occasion: _selectedOccasion,
                timeOfDay: _selectedTime,
              ),
            ),
          );
          if (mounted && result != 'regenerate') {
            Navigator.of(context).pop();
          }
        } else if (mounted) {
          // Not enough variety — tell the user exactly what's missing
          final missing =
              !fallbackHasTop && !fallbackHasFullBody && !fallbackHasEthnic
              ? 'Add a top (shirt, jacket, etc.) to create a complete outfit.'
              : 'Add more clothing items to generate a full outfit.';
          context.showSnackBarNow(
            SnackBar(
              content: Text(missing),
              backgroundColor: AppColors.warning,
              action: SnackBarAction(
                label: 'Add Items',
                textColor: Colors.white,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const WardrobeSetupScreen(),
                  ),
                ),
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Generation error: $e');
      if (mounted) {
        // Extract a human-readable message from backend validation errors
        String message = 'Could not generate outfit. Please try again.';
        final raw = e.toString();
        if (raw.contains('VALIDATION_ERROR') || raw.contains('400')) {
          message =
              'Some of your profile details are invalid. Please update your profile and try again.';
        } else if (raw.contains('401') || raw.contains('auth')) {
          message = 'Session expired. Please restart the app.';
        } else if (raw.contains('500') ||
            raw.contains('502') ||
            raw.contains('503')) {
          message = 'Server error. Please try again in a moment.';
        }
        context.showSnackBarNow(
          SnackBar(content: Text(message), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        backgroundColor: context.colors.background,
        title: Row(
          children: [
            Icon(Symbols.apparel, color: context.accentColor, size: 22),
            const SizedBox(width: 8),
            Text('Generate Outfit', style: AppTypography.headlineMedium),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Scrollable content
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Occasion selector
                  ExpandableChipSection<OccasionType>(
                    title: 'Occasion',
                    icon: Icons.event_outlined,
                    options: OccasionType.values,
                    selectedValue: _selectedOccasion,
                    labelBuilder: (o) => o.label,
                    onSelected: (o) => setState(
                      () => _selectedOccasion = o ?? OccasionType.casual,
                    ),
                    isRequired: true,
                    initiallyExpanded: true,
                  ),

                  const SizedBox(height: 12),

                  // Time of Day selector
                  ExpandableChipSection<TimeOfDayType>(
                    title: 'Time of Day',
                    icon: Icons.schedule_outlined,
                    options: TimeOfDayType.values,
                    selectedValue: _selectedTime,
                    labelBuilder: (t) => t.label,
                    onSelected: (t) => setState(
                      () => _selectedTime = t ?? TimeOfDayType.morning,
                    ),
                    isRequired: true,
                    initiallyExpanded: false,
                  ),

                  const SizedBox(height: 12),

                  // Special instructions
                  ExpandableTextField(
                    title: 'Special Instructions',
                    icon: Icons.edit_note_outlined,
                    hintText:
                        'e.g. "Keep it casual", "No bright colors", "Include my new jacket"',
                    onChanged: (val) => _customInstructions = val,
                    maxLines: 3,
                    initiallyExpanded: false,
                  ),

                  const SizedBox(height: 24),

                  // Wardrobe summary
                  _buildWardrobeSummary(),
                ],
              ),
            ),

            // Bottom generate button
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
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
                      : const Icon(Symbols.apparel),
                  label: Text(
                    _isGenerating ? 'Generating...' : 'Generate Outfit',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: context.accentColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWardrobeSummary() {
    final availableItems = DatabaseService.getAvailableItems();
    final totalItems = DatabaseService.getAllClothingItems().length;
    final inLaundry = totalItems - availableItems.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.checkroom, color: context.colors.textSecondary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${availableItems.length} items available',
                  style: AppTypography.bodyMedium,
                ),
                if (inLaundry > 0)
                  Text(
                    '$inLaundry items in laundry',
                    style: AppTypography.bodySmall.copyWith(
                      color: context.colors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms);
  }
}
