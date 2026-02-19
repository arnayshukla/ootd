import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../services/database_service.dart';
import '../../../services/tour_service.dart';
import 'generate_outfit_screen.dart';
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
                          Flexible(
                            child: Container(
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
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            outfit.timeOfDay.label,
                            style: AppTypography.bodySmall.copyWith(
                              color: Colors.white70,
                            ),
                            overflow: TextOverflow.ellipsis,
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

    final displayItems = items.take(4).toList();

    // 1 item → full bleed
    if (displayItems.length == 1) {
      return _buildItemImage(displayItems[0]);
    }

    // 2 items → side-by-side columns
    if (displayItems.length == 2) {
      return Row(
        children: [
          Expanded(child: _buildItemImage(displayItems[0])),
          Expanded(child: _buildItemImage(displayItems[1])),
        ],
      );
    }

    // 3 items → 1 large left + 2 stacked right
    if (displayItems.length == 3) {
      return Row(
        children: [
          Expanded(child: _buildItemImage(displayItems[0])),
          Expanded(
            child: Column(
              children: [
                Expanded(child: _buildItemImage(displayItems[1])),
                Expanded(child: _buildItemImage(displayItems[2])),
              ],
            ),
          ),
        ],
      );
    }

    // 4+ items → 2×2 grid
    return GridView.count(
      crossAxisCount: 2,
      physics: const NeverScrollableScrollPhysics(),
      children: List.generate(4, (i) {
        if (i < displayItems.length) {
          return _buildItemImage(displayItems[i]);
        }
        return _buildPlaceholder();
      }),
    );
  }

  Widget _buildItemImage(ClothingItem item) {
    return Image.file(
      File(item.imagePath),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => _buildPlaceholder(),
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
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => const GenerateOutfitScreen()),
        )
        .then((_) {
          // Refresh the list when returning
          if (mounted) {
            setState(() {});

            // Advance tour to feature overview when screen is dismissed
            if (TourService.instance.currentPhase == TourPhase.generateOutfit) {
              TourService.instance.onOutfitGenerated(context);
            }
          }
        });
  }
}
