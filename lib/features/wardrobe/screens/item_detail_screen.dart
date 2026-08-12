import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/clothing_item.dart';
import '../../../services/database_service.dart';
import '../../../services/color_service.dart';
import 'wear_history_screen.dart';
import '../../studio/application/studio_controller.dart';
import '../../studio/screens/studio_screen.dart';
import 'item_review_screen.dart';

class ItemDetailScreen extends StatefulWidget {
  final ClothingItem item;

  const ItemDetailScreen({super.key, required this.item});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  late ClothingItem _item;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Image Header
          SliverAppBar(
            expandedHeight: MediaQuery.of(context).size.height * 0.5,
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
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _item.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: _item.isFavorite ? AppColors.error : Colors.white,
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
                    Icons.edit_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                onPressed: _editItem,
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
                onPressed: _confirmDelete,
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Image.file(
                File(_item.imagePath),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => Container(
                  color: context.colors.surface,
                  child: Icon(
                    Icons.broken_image,
                    size: 64,
                    color: context.colors.textTertiary,
                  ),
                ),
              ),
            ),
          ),

          // Details
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category & Color Row
                  Row(
                    children: [
                      if (_item.dominantColor != null)
                        Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            color: _hexToColor(_item.dominantColor!),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.colors.surfaceBorder,
                              width: 2,
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: context.accentColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _item.category.label,
                          style: AppTypography.labelMedium.copyWith(
                            color: context.accentColor,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_item.inLaundry)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.local_laundry_service,
                                size: 14,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'In Laundry',
                                style: AppTypography.labelMedium.copyWith(
                                  color: AppColors.warning,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Brand
                  if (_item.brand != null) ...[
                    Text(_item.brand!, style: AppTypography.headlineLarge),
                    const SizedBox(height: 8),
                  ],

                  // Details Grid
                  _buildDetailsGrid(),

                  const SizedBox(height: 24),

                  // Wear Statistics
                  _buildStatsCard(),

                  const SizedBox(height: 24),

                  // Notes
                  if (_item.notes != null && _item.notes!.isNotEmpty) ...[
                    Text('Notes', style: AppTypography.labelLarge),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: context.colors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.colors.surfaceBorder),
                      ),
                      child: Text(
                        _item.notes!,
                        style: AppTypography.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Laundry Settings
                  Text('Laundry Settings', style: AppTypography.labelLarge),
                  const SizedBox(height: 12),
                  _buildLaundrySettings(),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsGrid() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        if (_item.material != null)
          _buildDetailChip(Icons.texture, _item.material!.label),
        if (_item.fit != null)
          _buildDetailChip(Icons.straighten, _item.fit!.label),
        if (_item.style != null)
          _buildDetailChip(Icons.style, _item.style!.label),
        if (_item.dominantColor != null)
          _buildDetailChip(
            Icons.color_lens,
            ColorService.getColorName(_item.dominantColor!),
          ),
      ],
    );
  }

  Widget _buildDetailChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.colors.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: context.colors.textSecondary),
          const SizedBox(width: 8),
          Text(label, style: AppTypography.labelMedium),
        ],
      ),
    );
  }

  Widget _buildStatsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Wear Statistics', style: AppTypography.labelLarge),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  '${_item.wearCount}',
                  'Times Worn',
                  Icons.repeat,
                ),
              ),
              Expanded(
                child: _buildStatItem(
                  '${_item.laundryThreshold - _item.wearCount}',
                  'Until Laundry',
                  Icons.local_laundry_service,
                ),
              ),
              Expanded(
                child: _buildStatItem(
                  _item.lastWornAt != null
                      ? _formatDate(_item.lastWornAt!)
                      : 'Never',
                  'Last Worn',
                  Icons.calendar_today,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _item.isAvailable ? _buildLookAroundItem : null,
              icon: const Icon(Icons.style_outlined),
              label: const Text('Build a look around this'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.coral),
            ),
          ),

          const SizedBox(height: 12),

          // Action buttons row
          Row(
            children: [
              // Wear button
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _item.inLaundry ? null : _wearItem,
                  icon: const Icon(Icons.checkroom, size: 18),
                  label: Text(_item.inLaundry ? 'In Laundry' : 'Wear'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (_item.wearCount > 0) ...[
                const SizedBox(width: 8),
                // Undo button
                OutlinedButton(
                  onPressed: _undoLastWear,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    side: BorderSide(color: context.colors.surfaceBorder),
                  ),
                  child: const Icon(Icons.undo, size: 18),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),

          // View history button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => WearHistoryScreen(item: _item),
                  ),
                );
              },
              icon: const Icon(Icons.history, size: 18),
              label: const Text('View History'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.accentColor,
                side: BorderSide(color: context.accentColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _toggleFavorite() {
    setState(() {
      _item.isFavorite = !_item.isFavorite;
      _item.save();
    });
  }

  Future<void> _buildLookAroundItem() async {
    final container = ProviderScope.containerOf(context, listen: false);
    await container
        .read(studioControllerProvider.notifier)
        .startFresh(anchor: _item);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StudioScreen()),
    );
  }

  void _wearItem() {
    _item.incrementWearCount();
    setState(() {});

    context.showSnackBarNow(
      const SnackBar(
        content: Text('Item marked as worn!'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Future<void> _undoLastWear() async {
    if (_item.wearCount == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: const Text('Undo Last Wear?'),
        content: const Text('This will decrease the wear count by 1.'),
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
      setState(() {
        _item.wearCount = (_item.wearCount - 1).clamp(0, 999);
        // If item was in laundry but now below threshold, take it out
        if (_item.inLaundry && _item.wearCount < _item.laundryThreshold) {
          _item.inLaundry = false;
        }
        _item.save();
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

  Widget _buildStatItem(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: context.accentColor, size: 24),
        const SizedBox(height: 8),
        Text(value, style: AppTypography.titleLarge),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTypography.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildLaundrySettings() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.repeat, color: context.colors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Laundry after', style: AppTypography.labelMedium),
                Text(
                  '${_item.laundryThreshold} wears',
                  style: AppTypography.bodySmall,
                ),
              ],
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: Icon(
                  Icons.remove_circle_outline,
                  color: context.colors.textSecondary,
                ),
                onPressed: _item.laundryThreshold > 1
                    ? () => _updateLaundryThreshold(_item.laundryThreshold - 1)
                    : null,
              ),
              Text(
                '${_item.laundryThreshold}',
                style: AppTypography.titleMedium,
              ),
              IconButton(
                icon: Icon(
                  Icons.add_circle_outline,
                  color: context.colors.textSecondary,
                ),
                onPressed: () =>
                    _updateLaundryThreshold(_item.laundryThreshold + 1),
              ),
            ],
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
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    return '${date.day}/${date.month}';
  }

  Color _hexToColor(String hex) {
    hex = hex.replaceFirst('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  }

  void _updateLaundryThreshold(int value) {
    setState(() {
      _item = _item.copyWith(laundryThreshold: value);
    });
    DatabaseService.saveClothingItem(_item);
  }

  void _editItem() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ItemReviewScreen(
          imagePath: _item.imagePath,
          existingItem: _item,
          onSave: () {
            // Refresh item from database
            final updated = DatabaseService.getClothingItem(_item.id);
            if (updated != null && mounted) {
              setState(() => _item = updated);
            }
          },
        ),
      ),
    );
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.colors.surface,
        title: const Text('Delete Item'),
        content: const Text(
          'Are you sure you want to remove this item from your wardrobe?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteItem();
            },
            child: Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteItem() async {
    final deletedItem = _item;

    await DatabaseService.deleteClothingItem(_item.id);

    if (mounted) {
      // Pass the deleted item back so the parent can show the snackbar & undo
      Navigator.of(context).pop({'deleted': true, 'item': deletedItem});
    }
  }
}
