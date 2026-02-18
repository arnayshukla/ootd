import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/expandable_chip_section.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../services/database_service.dart';
import '../../../services/llm_outfit_service.dart';
import '../../../services/tour_service.dart';
import '../../onboarding/screens/add_items_screen.dart';
import '../../../core/config/api_config.dart';
import 'outfit_detail_screen.dart';

class OutfitScreen extends ConsumerStatefulWidget {
  const OutfitScreen({super.key});

  @override
  ConsumerState<OutfitScreen> createState() => _OutfitScreenState();
}

class _OutfitScreenState extends ConsumerState<OutfitScreen> {
  late final GlobalKey _fabKey;

  @override
  void initState() {
    super.initState();
    _fabKey = TourService.instance.newOutfitFabKey;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Set up callback for tour to trigger generate sheet
    // Using didChangeDependencies because context is needed
    TourService.instance.onGenerateOutfitTapped = () {
      if (mounted) {
        _showGenerateSheet(context);
      }
    };
  }

  @override
  Widget build(BuildContext context) {
    final savedOutfits = DatabaseService.getAllOutfits();

    return Scaffold(
      body: savedOutfits.isEmpty
          ? _buildEmptyState()
          : _buildOutfitGrid(savedOutfits),
      floatingActionButton:
          FloatingActionButton.extended(
                key: _fabKey,
                heroTag: 'outfit_new_outfit_fab',
                onPressed: () => _showGenerateSheet(context),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('New Outfit'),
                backgroundColor: AppColors.accent,
              )
              .animate()
              .fadeIn(delay: 300.ms)
              .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1)),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: Icon(
                Icons.style_outlined,
                size: 64,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 24),
            Text('No Outfits Yet', style: AppTypography.headlineMedium),
            const SizedBox(height: 12),
            Text(
              'Generate your first AI-powered outfit by tapping the button below',
              style: AppTypography.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => _showGenerateSheet(context),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Generate First Outfit'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
              ),
            ),
          ],
        ).animate().fadeIn(duration: 400.ms),
      ),
    );
  }

  Widget _buildOutfitGrid(List<Outfit> outfits) {
    return CustomScrollView(
      slivers: [
        // Header
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('My Outfits', style: AppTypography.headlineMedium),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.surfaceBorder),
                  ),
                  child: Text(
                    '${outfits.length} outfit${outfits.length == 1 ? '' : 's'}',
                    style: AppTypography.labelMedium,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Grid of outfits
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.75,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildOutfitCard(outfits[index], index),
              childCount: outfits.length,
            ),
          ),
        ),

        // Bottom spacing for FAB
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  Widget _buildOutfitCard(Outfit outfit, int index) {
    final items = outfit.itemIds
        .map((id) => DatabaseService.getClothingItem(id))
        .where((item) => item != null)
        .cast<ClothingItem>()
        .toList();

    return GestureDetector(
      onTap: () => _openOutfitDetail(outfit),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Outfit preview - grid of item images
              _buildOutfitPreview(items),

              // Gradient overlay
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
                        Colors.black.withOpacity(0.85),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Occasion and time
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              outfit.occasion.label,
                              style: AppTypography.labelMedium.copyWith(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            outfit.timeOfDay.label,
                            style: AppTypography.bodySmall.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Wear count and AI badge
                      Row(
                        children: [
                          Icon(Icons.repeat, size: 14, color: Colors.white60),
                          const SizedBox(width: 4),
                          Text(
                            'Worn ${outfit.wearCount}x',
                            style: AppTypography.bodySmall.copyWith(
                              color: Colors.white60,
                            ),
                          ),
                          if (outfit.aiGenerated == true) ...[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.auto_awesome,
                              size: 14,
                              color: AppColors.accent,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Favorite indicator
              if (outfit.isFavorite)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.favorite,
                      color: AppColors.error,
                      size: 16,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 300.ms, delay: (index * 50).ms);
  }

  Widget _buildOutfitPreview(List<ClothingItem> items) {
    if (items.isEmpty) {
      return Container(
        color: AppColors.surfaceLight,
        child: const Center(
          child: Icon(Icons.style_outlined, color: AppColors.textTertiary),
        ),
      );
    }

    // Create a 2x2 grid of item images
    final displayItems = items.take(4).toList();

    if (displayItems.length == 1) {
      return Image.file(
        File(displayItems[0].imagePath),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }

    return GridView.count(
      crossAxisCount: 2,
      physics: const NeverScrollableScrollPhysics(),
      children: List.generate(4, (i) {
        if (i < displayItems.length) {
          return Image.file(
            File(displayItems[i].imagePath),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildPlaceholder(),
          );
        }
        return Container(color: AppColors.surfaceLight);
      }),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: AppColors.surfaceLight,
      child: const Icon(
        Icons.image_not_supported,
        color: AppColors.textTertiary,
      ),
    );
  }

  void _openOutfitDetail(Outfit outfit) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => OutfitDetailScreen(outfit: outfit),
          ),
        )
        .then((_) {
          // Refresh the list when returning
          if (mounted) setState(() {});
        });
  }

  void _showGenerateSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _GenerateOutfitSheet(),
    ).then((_) {
      // Refresh the list when returning
      if (mounted) {
        setState(() {});

        // Advance tour to feature overview when sheet is dismissed (save or cancel)
        // This ensures tour continues even if user doesn't save the outfit
        if (TourService.instance.currentPhase == TourPhase.generateOutfit) {
          TourService.instance.onOutfitGenerated(context);
        }
      }
    });
  }
}

/// Bottom sheet for generating new outfits
class _GenerateOutfitSheet extends ConsumerStatefulWidget {
  const _GenerateOutfitSheet();

  @override
  ConsumerState<_GenerateOutfitSheet> createState() =>
      _GenerateOutfitSheetState();
}

class _GenerateOutfitSheetState extends ConsumerState<_GenerateOutfitSheet> {
  OccasionType _selectedOccasion = OccasionType.casual;
  TimeOfDayType _selectedTime = TimeOfDayType.morning;
  Set<ClothingCategory> _lockedCategories =
      {}; // Categories that must be included (multi-select)
  List<ClothingItem> _suggestedItems = [];
  bool _isGenerating = false;
  String? _aiReasoning;

  // Controller to scroll to generated content
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  ScrollController? _listScrollController;

  // Categories available in user's wardrobe (with item counts)
  Map<ClothingCategory, int> get _availableCategories {
    final items = DatabaseService.getAvailableItems();
    final counts = <ClothingCategory, int>{};
    for (final item in items) {
      counts[item.category] = (counts[item.category] ?? 0) + 1;
    }
    return counts;
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  /// Scroll to show generated outfit after successful generation
  void _scrollToResults() {
    // First expand the sheet
    _sheetController.animateTo(
      0.95,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );

    // Then scroll the list to bottom
    Future.delayed(const Duration(milliseconds: 350), () {
      if (_listScrollController != null && _listScrollController!.hasClients) {
        _listScrollController!.animateTo(
          _listScrollController!.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        _listScrollController = scrollController;
        return Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome, color: AppColors.accent),
                    const SizedBox(width: 8),
                    Text(
                      'Generate Outfit',
                      style: AppTypography.headlineMedium,
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),

              const Divider(color: AppColors.surfaceBorder),

              // Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Occasion Selection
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

                    // Time of Day Selection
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

                    // Must Include Category (Lock Item)
                    _buildMustIncludeSection(),

                    const SizedBox(height: 24),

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
                        label: Text(
                          _isGenerating ? 'Generating...' : 'Generate Outfit',
                        ),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),

                    // Generated outfit preview
                    if (_suggestedItems.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      const Divider(color: AppColors.surfaceBorder),
                      const SizedBox(height: 16),

                      // Items preview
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
                                border: Border.all(
                                  color: AppColors.surfaceBorder,
                                ),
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

                      // AI Reasoning
                      if (_aiReasoning != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.accent.withOpacity(0.1),
                                AppColors.accentDark.withOpacity(0.05),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.accent.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.auto_awesome,
                                color: AppColors.accent,
                                size: 24,
                              ),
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
                                    Text(
                                      _aiReasoning!,
                                      style: AppTypography.bodyMedium,
                                    ),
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
                              onPressed: () => setState(() {
                                _suggestedItems = [];
                                _aiReasoning = null;
                              }),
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
              ),
            ],
          ),
        );
      },
    );
  }

  /// Build the "Must Include" category selector (multi-select)
  Widget _buildMustIncludeSection() {
    final categories = _availableCategories;

    if (categories.isEmpty) {
      return const SizedBox.shrink();
    }

    // Sort categories by count (most items first)
    final sortedCategories = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Build display text for selected categories
    String selectedDisplay;
    if (_lockedCategories.isEmpty) {
      selectedDisplay = 'None';
    } else if (_lockedCategories.length == 1) {
      selectedDisplay = _lockedCategories.first.label;
    } else {
      selectedDisplay = '${_lockedCategories.length} selected';
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: Icon(
            Icons.lock_outline,
            color: _lockedCategories.isNotEmpty
                ? AppColors.accent
                : AppColors.textSecondary,
            size: 22,
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'Must Include',
                  style: AppTypography.labelLarge.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (_lockedCategories.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    selectedDisplay,
                    style: AppTypography.labelMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text(
                  'None',
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Clear all button if any selected
                  if (_lockedCategories.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _lockedCategories.clear()),
                        child: Text(
                          'Clear all',
                          style: AppTypography.labelMedium.copyWith(
                            color: AppColors.accent,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      // Category options with counts (multi-select FilterChip)
                      ...sortedCategories.map((entry) {
                        final category = entry.key;
                        final count = entry.value;
                        final isSelected = _lockedCategories.contains(category);

                        return FilterChip(
                          label: Text('${category.label} ($count)'),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _lockedCategories.add(category);
                              } else {
                                _lockedCategories.remove(category);
                              }
                            });
                          },
                          selectedColor: AppColors.accent,
                          backgroundColor: AppColors.surfaceLight,
                          checkmarkColor: Colors.white,
                          labelStyle: AppTypography.labelMedium.copyWith(
                            color: isSelected
                                ? Colors.white
                                : AppColors.textSecondary,
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateOutfit() async {
    setState(() {
      _isGenerating = true;
      _aiReasoning = null;
    });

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
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AddItemsScreen()),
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
        try {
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
            age: profile?.age,
          );

          if (llmOutfits.isNotEmpty) {
            final suggestion = llmOutfits[0];
            debugPrint('AI Outfit suggestion keys: ${suggestion.keys}');

            // Safe cast - items might come as List<dynamic>
            final rawItems = suggestion['items'];
            debugPrint('AI Outfit rawItems type: ${rawItems.runtimeType}');

            List<ClothingItem> items;
            if (rawItems is List<ClothingItem>) {
              items = rawItems;
            } else if (rawItems is List) {
              items = rawItems.cast<ClothingItem>().toList();
            } else {
              debugPrint('AI Outfit ERROR: items is not a List!');
              throw Exception('Invalid items type: ${rawItems.runtimeType}');
            }

            final reasoning = suggestion['reasoning'] as String? ?? '';
            debugPrint('AI Outfit items count: ${items.length}');
            debugPrint('AI Outfit reasoning: $reasoning');

            if (items.isEmpty) {
              debugPrint('AI Outfit WARNING: items list is empty!');
              throw Exception('No valid items in outfit');
            }

            if (mounted) {
              setState(() {
                _suggestedItems = items;
                _aiReasoning = reasoning;
              });
            }
            debugPrint(
              'State updated: _suggestedItems now has ${_suggestedItems.length} items',
            );

            // Scroll to show the generated results
            _scrollToResults();
            return;
          }
        } catch (e) {
          debugPrint('LLM generation failed: $e');
          if (mounted) {
            context.showSnackBarNow(
              const SnackBar(
                content: Text('Using basic outfit generation.'),
                backgroundColor: AppColors.warning,
              ),
            );
          }
        }
      }

      // Fallback: Rule-based generation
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

      if (mounted) {
        setState(() {
          _suggestedItems = outfit;
          _aiReasoning = null;
        });
      }

      // Scroll to show the generated results
      if (outfit.isNotEmpty) {
        _scrollToResults();
      }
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
      aiGenerated: _aiReasoning != null,
      aiReasoning: _aiReasoning,
    );

    await DatabaseService.saveOutfit(outfit);

    if (mounted) {
      // Pop the bottom sheet first
      // The tour will be advanced in _showGenerateSheet's .then() callback
      Navigator.pop(context);

      // Show success message
      context.showSnackBarNow(
        const SnackBar(
          content: Text('Outfit saved!'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }
}
