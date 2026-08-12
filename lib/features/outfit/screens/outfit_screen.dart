import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/editorial_ui.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../services/database_service.dart';
import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'outfit_detail_screen.dart';
import '../../studio/application/studio_controller.dart';
import '../../studio/screens/studio_screen.dart';
import '../../trip/screens/trip_input_screen.dart';

class OutfitScreen extends ConsumerStatefulWidget {
  const OutfitScreen({super.key});

  @override
  ConsumerState<OutfitScreen> createState() => _OutfitScreenState();
}

class _OutfitScreenState extends ConsumerState<OutfitScreen> {
  OccasionType? _selectedOccasion;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            EditorialHeader(
              eyebrow: 'Saved and worn',
              title: 'Your looks',
              subtitle: 'Keep the combinations that feel like you.',
              action: IconButton(
                tooltip: 'Plan a trip',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TripInputScreen()),
                ),
                icon: const Icon(Icons.flight_outlined),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('All looks'),
                      selected: _selectedOccasion == null,
                      onSelected: (_) =>
                          setState(() => _selectedOccasion = null),
                    ),
                  ),
                  ...OccasionType.values.map(
                    (occasion) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(occasion.label),
                        selected: _selectedOccasion == occasion,
                        onSelected: (_) =>
                            setState(() => _selectedOccasion = occasion),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ValueListenableBuilder<Box<Outfit>>(
                valueListenable: DatabaseService.outfitBox.listenable(),
                builder: (context, box, _) {
                  final savedOutfits =
                      DatabaseService.getAllOutfits()
                          .where(
                            (outfit) =>
                                _selectedOccasion == null ||
                                outfit.occasion == _selectedOccasion,
                          )
                          .toList()
                        ..sort((a, b) {
                          if (a.isFavorite != b.isFavorite) {
                            return a.isFavorite ? -1 : 1;
                          }
                          if (a.wearCount != b.wearCount) {
                            return b.wearCount.compareTo(a.wearCount);
                          }
                          return b.createdAt.compareTo(a.createdAt);
                        });

                  return savedOutfits.isEmpty
                      ? _buildEmptyState()
                      : _buildOutfitGrid(savedOutfits);
                },
              ),
            ),
          ],
        ),
      ),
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
                color: context.colors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: context.colors.surfaceBorder),
              ),
              child: Icon(
                Symbols.apparel,
                size: 64,
                color: context.accentColor,
              ),
            ),
            const SizedBox(height: 24),
            Text('No Outfits Yet', style: AppTypography.headlineMedium),
            const SizedBox(height: 12),
            Text(
              'Create a look from the pieces you already own.',
              style: AppTypography.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _startNewLook,
              icon: const Icon(Symbols.apparel),
              label: const Text('Start a look'),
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
                    color: context.colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.colors.surfaceBorder),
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
      onLongPress: () => _editInStudio(outfit),
      child: Container(
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.colors.surfaceBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Outfit preview - grid of item images
              _buildOutfitPreview(items),

              // Quiet paper caption keeps the garments visually dominant.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.colors.surface.withValues(alpha: .94),
                    border: Border(
                      top: BorderSide(color: context.colors.surfaceBorder),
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
                                color: AppColors.butter.withValues(alpha: .7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                outfit.occasion.label,
                                style: AppTypography.labelMedium.copyWith(
                                  color: context.colors.textPrimary,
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
                              color: context.colors.textSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Wear count and AI badge
                      Row(
                        children: [
                          Icon(
                            Icons.repeat,
                            size: 14,
                            color: context.colors.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Worn ${outfit.wearCount}x',
                            style: AppTypography.bodySmall.copyWith(
                              color: context.colors.textTertiary,
                            ),
                          ),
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
                      color: Colors.black.withValues(alpha: 0.5),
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
        color: context.colors.surfaceLight,
        child: Center(
          child: Icon(Symbols.apparel, color: context.colors.textTertiary),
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
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => _buildPlaceholder(),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: context.colors.surfaceLight,
      child: Icon(
        Icons.image_not_supported,
        color: context.colors.textTertiary,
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

  Future<void> _startNewLook() async {
    await ref.read(studioControllerProvider.notifier).startFresh();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StudioScreen()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _editInStudio(Outfit outfit) async {
    await ref.read(studioControllerProvider.notifier).loadOutfit(outfit);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StudioScreen()),
    );
    if (mounted) setState(() {});
  }
}
