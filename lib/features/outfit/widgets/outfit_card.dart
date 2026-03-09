import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../models/clothing_item.dart';

class OutfitCard extends StatelessWidget {
  final List<ClothingItem> items;
  final String name;
  final int? rank;
  final String? occasionFit;
  final String? silhouetteLogic;
  final String? colorLogic;
  final String? comfortPracticality;
  final String? legacyReasoning;

  const OutfitCard({
    super.key,
    required this.items,
    this.name = 'Outfit',
    this.rank,
    this.occasionFit,
    this.silhouetteLogic,
    this.colorLogic,
    this.comfortPracticality,
    this.legacyReasoning,
  });

  @override
  Widget build(BuildContext context) {
    final hasStructuredReasoning =
        occasionFit != null ||
        silhouetteLogic != null ||
        colorLogic != null ||
        comfortPracticality != null;

    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.colors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Rank badge + name
                Row(
                  children: [
                    if (rank != null) ...[
                      _buildRankBadge(context, rank!),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        name,
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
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
                          border: Border.all(
                            color: context.colors.surfaceBorder,
                          ),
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
                                  color: context.colors.surfaceLight,
                                  child: Icon(
                                    Icons.broken_image,
                                    color: context.colors.textTertiary,
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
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
                  _buildStructuredReasoning(context)
                else if (legacyReasoning != null && legacyReasoning!.isNotEmpty)
                  _buildLegacyReasoning(context, legacyReasoning!),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }

  Widget _buildRankBadge(BuildContext context, int rank) {
    final colors = {
      1: context.accentColor,
      2: AppColors.accentLight,
      3: context.colors.textSecondary,
    };

    final labels = {1: '1', 2: '2', 3: '3'};

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: (colors[rank] ?? context.colors.textTertiary).withValues(
          alpha: 0.15,
        ),
        border: Border.all(
          color: (colors[rank] ?? context.colors.textTertiary).withValues(
            alpha: 0.4,
          ),
        ),
      ),
      child: Center(
        child: Text(
          labels[rank] ?? '#$rank',
          style: AppTypography.labelMedium.copyWith(
            color: colors[rank] ?? context.colors.textTertiary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildStructuredReasoning(BuildContext context) {
    final sections = <_ReasoningItem>[
      if (occasionFit != null)
        _ReasoningItem(Icons.event_outlined, 'Occasion Fit', occasionFit!),
      if (silhouetteLogic != null)
        _ReasoningItem(
          Icons.straighten_outlined,
          'Silhouette',
          silhouetteLogic!,
        ),
      if (colorLogic != null)
        _ReasoningItem(Icons.palette_outlined, 'Color Logic', colorLogic!),
      if (comfortPracticality != null)
        _ReasoningItem(Icons.spa_outlined, 'Comfort', comfortPracticality!),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            context.accentColor.withValues(alpha: 0.08),
            AppColors.accentDark.withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.accentColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Styling Notes',
                style: AppTypography.labelMedium.copyWith(
                  color: context.accentColor,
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
                  Icon(s.icon, size: 16, color: context.colors.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.label,
                          style: AppTypography.bodySmall.copyWith(
                            color: context.colors.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.text,
                          style: AppTypography.bodySmall.copyWith(
                            color: context.colors.textSecondary,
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

  Widget _buildLegacyReasoning(BuildContext context, String reasoning) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            context.accentColor.withValues(alpha: 0.08),
            AppColors.accentDark.withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.accentColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome, color: context.accentColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Stylist Says',
                  style: AppTypography.labelMedium.copyWith(
                    color: context.accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  reasoning,
                  style: AppTypography.bodySmall.copyWith(
                    color: context.colors.textSecondary,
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

class _ReasoningItem {
  final IconData icon;
  final String label;
  final String text;
  const _ReasoningItem(this.icon, this.label, this.text);
}
