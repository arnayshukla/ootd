import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../services/database_service.dart';
import '../../../services/outfit_image_generator.dart';
import '../../wardrobe/screens/item_detail_screen.dart';
import '../../studio/application/studio_controller.dart';
import '../../studio/screens/studio_screen.dart';
import '../../../services/style_preference_service.dart';

class OutfitDetailScreen extends StatefulWidget {
  final Outfit outfit;

  const OutfitDetailScreen({super.key, required this.outfit});

  @override
  State<OutfitDetailScreen> createState() => _OutfitDetailScreenState();
}

class _OutfitDetailScreenState extends State<OutfitDetailScreen> {
  late Outfit _outfit;
  List<ClothingItem> _items = [];

  @override
  void initState() {
    super.initState();
    _outfit = widget.outfit;
    _loadItems();
  }

  void _loadItems() {
    _items = _outfit.itemIds
        .map((id) => DatabaseService.getClothingItem(id))
        .where((item) => item != null)
        .cast<ClothingItem>()
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Hero image / preview
          SliverAppBar(
            expandedHeight: MediaQuery.of(context).size.height * 0.45,
            pinned: true,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back_ios_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            actions: [
              IconButton(
                tooltip: _outfit.isFavorite
                    ? 'Remove from favourites'
                    : 'Add to favourites',
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _outfit.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: _outfit.isFavorite ? AppColors.coral : Colors.white,
                    size: 20,
                  ),
                ),
                onPressed: _toggleFavorite,
              ),
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.share_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                onPressed: _shareOutfit,
              ),
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.delete_outline,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                onPressed: _deleteOutfit,
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(background: _buildOutfitPreview()),
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tags row
                  Row(
                    children: [
                      _buildTag(_outfit.occasion.label, context.accentColor),
                      const SizedBox(width: 8),
                      _buildTag(
                        _outfit.timeOfDay.label,
                        context.colors.surfaceLight,
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Items in this outfit
                  Text('Items in this outfit', style: AppTypography.labelLarge),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 100,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return GestureDetector(
                          onTap: () => _openItemDetail(item),
                          child:
                              Container(
                                width: 80,
                                margin: const EdgeInsets.only(right: 12),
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
                                          color: context.colors.surface,
                                          child: const Icon(Icons.broken_image),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        right: 0,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          color: Colors.black.withValues(
                                            alpha: 0.7,
                                          ),
                                          child: Text(
                                            item.category.label,
                                            style: AppTypography.bodySmall
                                                .copyWith(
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
                              ).animate().fadeIn(
                                duration: 200.ms,
                                delay: (index * 50).ms,
                              ),
                        );
                      },
                    ),
                  ),

                  // AI Styling Notes (structured or legacy)
                  if (_hasStructuredReasoning() ||
                      (_outfit.aiReasoning != null &&
                          _outfit.aiReasoning!.isNotEmpty)) ...[
                    const SizedBox(height: 24),

                    // Outfit name + formula (if available)
                    if (_outfit.name != null && _outfit.name!.isNotEmpty) ...[
                      Text(_outfit.name!, style: AppTypography.titleMedium),
                      if (_outfit.aiFormula != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _outfit.aiFormula!,
                          style: AppTypography.bodySmall.copyWith(
                            color: context.colors.textSecondary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                    ],

                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: context.accentColor.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Styling Notes',
                                style: AppTypography.labelLarge.copyWith(
                                  color: context.accentColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_hasStructuredReasoning()) ...[
                            if (_outfit.aiOccasionFit != null)
                              _buildReasoningRow(
                                Icons.event_outlined,
                                'Occasion Fit',
                                _outfit.aiOccasionFit!,
                              ),
                            if (_outfit.aiSilhouetteLogic != null)
                              _buildReasoningRow(
                                Icons.straighten_outlined,
                                'Silhouette',
                                _outfit.aiSilhouetteLogic!,
                              ),
                            if (_outfit.aiColorLogic != null)
                              _buildReasoningRow(
                                Icons.palette_outlined,
                                'Color Logic',
                                _outfit.aiColorLogic!,
                              ),
                            if (_outfit.aiComfortPracticality != null)
                              _buildReasoningRow(
                                Icons.spa_outlined,
                                'Comfort',
                                _outfit.aiComfortPracticality!,
                              ),
                          ] else
                            Text(
                              _outfit.aiReasoning!,
                              style: AppTypography.bodyMedium.copyWith(
                                color: context.colors.textSecondary,
                                height: 1.5,
                              ),
                            ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 200.ms),
                  ],

                  // Details section
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.colors.surfaceBorder),
                    ),
                    child: Column(
                      children: [
                        _buildDetailRow(
                          Icons.repeat,
                          'Worn',
                          '${_outfit.wearCount} time${_outfit.wearCount == 1 ? '' : 's'}',
                        ),
                        Divider(
                          color: context.colors.surfaceBorder,
                          height: 24,
                        ),
                        _buildDetailRow(
                          Icons.calendar_today_outlined,
                          'Created',
                          _formatDate(_outfit.createdAt),
                        ),
                        if (_outfit.lastWornAt != null) ...[
                          Divider(
                            color: context.colors.surfaceBorder,
                            height: 24,
                          ),
                          _buildDetailRow(
                            Icons.history,
                            'Last worn',
                            _formatDate(_outfit.lastWornAt!),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _editInStudio,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit in Studio'),
                    ),
                  ),

                  const SizedBox(height: 10),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _duplicateInStudio,
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('Duplicate as a new look'),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _wearOutfit,
                          icon: const Icon(Icons.checkroom),
                          label: const Text('Wear This Outfit'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      if (_outfit.wearCount > 0) ...[
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: _undoLastWear,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Icon(Icons.undo),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleFavorite() async {
    setState(() => _outfit.isFavorite = !_outfit.isFavorite);
    await DatabaseService.saveOutfit(_outfit);
  }

  Future<void> _duplicateInStudio() async {
    await _editInStudio();
  }

  Widget _buildOutfitPreview() {
    if (_items.isEmpty) {
      return Container(
        color: context.colors.surfaceLight,
        child: Center(
          child: Icon(
            Symbols.apparel,
            size: 64,
            color: context.colors.textTertiary,
          ),
        ),
      );
    }

    // Create a grid preview of items
    return Container(
      color: context.colors.surfaceLight,
      child: GridView.count(
        crossAxisCount: 2,
        physics: const NeverScrollableScrollPhysics(),
        children: List.generate(4, (i) {
          if (i < _items.length) {
            return Image.file(
              File(_items[i].imagePath),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                color: context.colors.surface,
                child: const Icon(Icons.broken_image),
              ),
            );
          }
          return Container(color: context.colors.surface);
        }),
      ),
    );
  }

  Widget _buildTag(
    String text,
    Color backgroundColor, {
    IconData? icon,
    Color? iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 14,
              color: iconColor ?? context.colors.textPrimary,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: AppTypography.labelMedium.copyWith(
              color: backgroundColor == context.accentColor
                  ? Colors.white
                  : context.colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: context.colors.textTertiary),
        const SizedBox(width: 12),
        Text(label, style: AppTypography.bodyMedium),
        const Spacer(),
        Text(
          value,
          style: AppTypography.bodyMedium.copyWith(
            color: context.colors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  bool _hasStructuredReasoning() {
    return _outfit.aiOccasionFit != null ||
        _outfit.aiSilhouetteLogic != null ||
        _outfit.aiColorLogic != null ||
        _outfit.aiComfortPracticality != null;
  }

  Widget _buildReasoningRow(IconData icon, String label, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: context.colors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.bodySmall.copyWith(
                    color: context.colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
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
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) return 'Today';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';

    return '${date.day}/${date.month}/${date.year}';
  }

  void _openItemDetail(ClothingItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => ItemDetailScreen(item: item)),
    );
  }

  Future<void> _wearOutfit() async {
    // Update outfit wear count
    _outfit.wear();
    await StylePreferenceService.recordWorn(_outfit);

    int newlyLaundryCount = 0;

    // Update each item's wear count
    for (final item in _items) {
      final wasInLaundry = item.inLaundry;
      item.incrementWearCount();
      if (item.inLaundry && !wasInLaundry) {
        newlyLaundryCount++;
      }
    }

    setState(() {
      // Refresh items to show updated laundry status
      _loadItems();
    });

    if (mounted) {
      if (newlyLaundryCount > 0) {
        context.showSnackBarNow(
          SnackBar(
            content: Text(
              newlyLaundryCount == 1
                  ? '1 item now needs washing — check Laundry tab.'
                  : '$newlyLaundryCount items now need washing — check Laundry tab.',
            ),
            backgroundColor: AppColors.warning,
          ),
        );
      } else {
        context.showSnackBarNow(
          const SnackBar(
            content: Text('Outfit marked as worn!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _editInStudio() async {
    final container = ProviderScope.containerOf(context, listen: false);
    await container.read(studioControllerProvider.notifier).loadOutfit(_outfit);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StudioScreen()),
    );
  }

  Future<void> _undoLastWear() async {
    if (_outfit.wearCount == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: const Text('Undo Last Wear?'),
        content: const Text(
          'This will decrease the wear count for this outfit and all items in it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Undo'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // Decrease outfit wear count
      _outfit.wearCount = (_outfit.wearCount - 1).clamp(0, 999);
      _outfit.save();

      // Decrease each item's wear count
      for (final item in _items) {
        if (item.wearCount > 0) {
          item.wearCount--;
          // If item was in laundry but now below threshold, take it out
          if (item.inLaundry && item.wearCount < item.laundryThreshold) {
            item.inLaundry = false;
          }
          item.save();
        }
      }

      setState(() {
        _loadItems();
      });

      if (mounted) {
        context.showSnackBarNow(
          const SnackBar(
            content: Text('Wear count decreased'),
            backgroundColor: AppColors.info,
          ),
        );
      }
    }
  }

  Future<void> _shareOutfit() async {
    for (final item in _items) {
      if (!File(item.imagePath).existsSync()) {
        if (mounted) {
          context.showSnackBarNow(
            const SnackBar(
              content: Text(
                'Cannot share: Some clothing items have missing images.',
              ),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }
    }

    try {
      context.showSnackBarNow(
        const SnackBar(
          content: Text('Generating outfit image...'),
          duration: Duration(seconds: 2),
        ),
      );

      final imageFile = await OutfitImageGenerator.generateOutfitImage(_outfit);

      if (imageFile != null && mounted) {
        final box = context.findRenderObject() as RenderBox?;
        await Share.shareXFiles(
          [XFile(imageFile.path)],
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        );
      } else if (mounted) {
        context.showSnackBarNow(
          const SnackBar(
            content: Text('Failed to generate outfit image'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBarNow(
          SnackBar(
            content: Text('Error sharing outfit: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _deleteOutfit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: const Text('Delete Outfit?'),
        content: const Text(
          'This will permanently delete this outfit. The clothing items will not be affected.',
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
      await DatabaseService.deleteOutfit(_outfit.id);

      if (mounted) {
        Navigator.of(context).pop();
        context.showSnackBarNow(
          const SnackBar(content: Text('Outfit deleted')),
        );
      }
    }
  }
}
