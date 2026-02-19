import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../services/database_service.dart';

/// Displays up to 3 ranked AI-generated outfit suggestions in a page-view carousel.
class OutfitResultsScreen extends StatefulWidget {
  final List<Map<String, dynamic>> outfits;
  final OccasionType occasion;
  final TimeOfDayType timeOfDay;

  const OutfitResultsScreen({
    super.key,
    required this.outfits,
    required this.occasion,
    required this.timeOfDay,
  });

  @override
  State<OutfitResultsScreen> createState() => _OutfitResultsScreenState();
}

class _OutfitResultsScreenState extends State<OutfitResultsScreen> {
  late final PageController _pageController;
  int _currentPage = 0;
  final Set<int> _savedIndices = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.9);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _saveOutfit(int index) async {
    final outfitData = widget.outfits[index];
    final items = outfitData['items'] as List<ClothingItem>;

    final outfit = Outfit(
      itemIds: items.map((item) => item.id).toList(),
      occasionIndex: widget.occasion.index,
      timeOfDayIndex: widget.timeOfDay.index,
      aiGenerated: true,
      aiReasoning: outfitData['reasoning'] as String?,
      name: outfitData['name'] as String?,
      aiFormula: outfitData['formula'] as String?,
      aiRank: outfitData['rank'] as int?,
      aiOccasionFit: outfitData['occasionFit'] as String?,
      aiSilhouetteLogic: outfitData['silhouetteLogic'] as String?,
      aiColorLogic: outfitData['colorLogic'] as String?,
      aiComfortPracticality: outfitData['comfortPracticality'] as String?,
    );

    await DatabaseService.saveOutfit(outfit);

    if (mounted) {
      setState(() => _savedIndices.add(index));
      context.showSnackBarNow(
        const SnackBar(
          content: Text('Outfit saved!'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Row(
          children: [
            Icon(Icons.auto_awesome, color: AppColors.accent, size: 22),
            const SizedBox(width: 8),
            Text('AI Suggestions', style: AppTypography.headlineMedium),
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
            // Page indicator
            if (widget.outfits.length > 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    widget.outfits.length,
                    (i) => AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: _currentPage == i ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _currentPage == i
                            ? AppColors.accent
                            : AppColors.surfaceBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),

            // Outfit carousel
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.outfits.length,
                onPageChanged: (page) => setState(() => _currentPage = page),
                itemBuilder: (context, index) =>
                    _buildOutfitCard(widget.outfits[index], index),
              ),
            ),

            // Bottom actions
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Regenerate button
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Regenerate'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(color: AppColors.surfaceBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Save current outfit button
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _savedIndices.contains(_currentPage)
                          ? null
                          : () => _saveOutfit(_currentPage),
                      icon: Icon(
                        _savedIndices.contains(_currentPage)
                            ? Icons.check
                            : Icons.bookmark_add_outlined,
                      ),
                      label: Text(
                        _savedIndices.contains(_currentPage)
                            ? 'Saved'
                            : 'Save Outfit',
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppColors.surface,
                        disabledForegroundColor: AppColors.success,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOutfitCard(Map<String, dynamic> outfitData, int index) {
    final name = outfitData['name'] as String? ?? 'Outfit ${index + 1}';
    final items = outfitData['items'] as List<ClothingItem>;
    final formula = outfitData['formula'] as String?;
    final rank = outfitData['rank'] as int?;
    final occasionFit = outfitData['occasionFit'] as String?;
    final silhouetteLogic = outfitData['silhouetteLogic'] as String?;
    final colorLogic = outfitData['colorLogic'] as String?;
    final comfortPracticality = outfitData['comfortPracticality'] as String?;
    final legacyReasoning = outfitData['reasoning'] as String?;

    final hasStructuredReasoning =
        occasionFit != null ||
        silhouetteLogic != null ||
        colorLogic != null ||
        comfortPracticality != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _savedIndices.contains(index)
                ? AppColors.success.withValues(alpha: 0.5)
                : AppColors.surfaceBorder,
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Rank badge + name
            Row(
              children: [
                if (rank != null) ...[
                  _buildRankBadge(rank),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: AppTypography.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (formula != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          formula,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_savedIndices.contains(index))
                  Icon(Icons.check_circle, color: AppColors.success, size: 24),
              ],
            ),

            const SizedBox(height: 16),

            // Item preview images
            SizedBox(
              height: 110,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final item = items[i];
                  return Container(
                    width: 85,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.surfaceBorder),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(
                            File(item.imagePath),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: AppColors.surfaceLight,
                              child: const Icon(
                                Icons.broken_image,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              color: Colors.black.withValues(alpha: 0.7),
                              child: Text(
                                item.category.label,
                                style: AppTypography.bodySmall.copyWith(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ).animate().fadeIn(duration: 200.ms, delay: (i * 60).ms);
                },
              ),
            ),

            const SizedBox(height: 16),

            // Reasoning section
            if (hasStructuredReasoning)
              _buildStructuredReasoning(
                occasionFit: occasionFit,
                silhouetteLogic: silhouetteLogic,
                colorLogic: colorLogic,
                comfortPracticality: comfortPracticality,
              )
            else if (legacyReasoning != null && legacyReasoning.isNotEmpty)
              _buildLegacyReasoning(legacyReasoning),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildRankBadge(int rank) {
    final colors = {
      1: AppColors.accent,
      2: AppColors.accentLight,
      3: AppColors.textSecondary,
    };

    final labels = {1: '1st', 2: '2nd', 3: '3rd'};

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: (colors[rank] ?? AppColors.textTertiary).withValues(alpha: 0.15),
        border: Border.all(
          color: (colors[rank] ?? AppColors.textTertiary).withValues(
            alpha: 0.4,
          ),
        ),
      ),
      child: Center(
        child: Text(
          labels[rank] ?? '#$rank',
          style: AppTypography.labelMedium.copyWith(
            color: colors[rank] ?? AppColors.textTertiary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildStructuredReasoning({
    String? occasionFit,
    String? silhouetteLogic,
    String? colorLogic,
    String? comfortPracticality,
  }) {
    final sections = <_ReasoningItem>[
      if (occasionFit != null)
        _ReasoningItem(Icons.event_outlined, 'Occasion Fit', occasionFit),
      if (silhouetteLogic != null)
        _ReasoningItem(
          Icons.straighten_outlined,
          'Silhouette',
          silhouetteLogic,
        ),
      if (colorLogic != null)
        _ReasoningItem(Icons.palette_outlined, 'Color Logic', colorLogic),
      if (comfortPracticality != null)
        _ReasoningItem(Icons.spa_outlined, 'Comfort', comfortPracticality),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.accent.withValues(alpha: 0.08),
            AppColors.accentDark.withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.accent, size: 18),
              const SizedBox(width: 6),
              Text(
                'AI Styling Notes',
                style: AppTypography.labelMedium.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...sections.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(s.icon, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.label,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.text,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 200.ms);
  }

  Widget _buildLegacyReasoning(String reasoning) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.accent.withValues(alpha: 0.08),
            AppColors.accentDark.withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome, color: AppColors.accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Stylist Says',
                  style: AppTypography.labelMedium.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  reasoning,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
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

/// Simple data class for reasoning items
class _ReasoningItem {
  final IconData icon;
  final String label;
  final String text;
  const _ReasoningItem(this.icon, this.label, this.text);
}
