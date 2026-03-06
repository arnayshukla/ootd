import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/clothing_item.dart';
import '../../../services/database_service.dart';
import '../../../services/analytics_service.dart';
import '../../../services/tour_service.dart';

class LaundryScreen extends ConsumerStatefulWidget {
  const LaundryScreen({super.key});

  @override
  ConsumerState<LaundryScreen> createState() => _LaundryScreenState();
}

class _LaundryScreenState extends ConsumerState<LaundryScreen> {
  List<ClothingItem> _laundryItems = [];

  @override
  void initState() {
    super.initState();
    _loadLaundryItems();
    // Show laundry tip on first visit — position-based on the laundry tab area
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = MediaQuery.of(context).size;
      final tabWidth = size.width / 3;
      TourService.instance.showTipIfNeeded(
        AppTip.laundryTracking,
        context,
        targetPosition: TargetPosition(
          Size(tabWidth, 56),
          Offset(tabWidth * 2, size.height - 56),
        ),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh when screen becomes visible
    _loadLaundryItems();
  }

  void _loadLaundryItems() {
    setState(() {
      _laundryItems = DatabaseService.getLaundryItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Reload items every time this screen is built (when tab is selected)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadLaundryItems();
      }
    });

    return Column(
      children: [
        // Header Card
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.warning.withValues(alpha: 0.2),
                AppColors.warning.withValues(alpha: 0.1),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.local_laundry_service,
                  color: AppColors.warning,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_laundryItems.length} items',
                      style: AppTypography.headlineLarge,
                    ),
                    Text('need washing', style: AppTypography.bodyMedium),
                  ],
                ),
              ),
              if (_laundryItems.isNotEmpty)
                ElevatedButton.icon(
                  onPressed: _confirmResetAll,
                  icon: const Icon(Icons.done_all, size: 18),
                  label: const Text('Done'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
            ],
          ),
        ).animate().fadeIn(duration: 300.ms),

        // Items List
        Expanded(
          child: _laundryItems.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _laundryItems.length,
                  itemBuilder: (context, index) {
                    return _buildLaundryItem(_laundryItems[index], index);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildLaundryItem(ClothingItem item, int index) {
    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.success,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.check, color: Colors.white, size: 28),
      ),
      onDismissed: (_) => _resetItem(item),
      child:
          Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Row(
                  children: [
                    // Image
                    ClipRRect(
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(15),
                      ),
                      child: SizedBox(
                        width: 80,
                        height: 80,
                        child: Image.file(
                          File(item.imagePath),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: AppColors.surfaceLight,
                            child: const Icon(Icons.broken_image),
                          ),
                        ),
                      ),
                    ),
                    // Details
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.category.label,
                              style: AppTypography.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.repeat,
                                  size: 14,
                                  color: AppColors.textTertiary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Worn ${item.wearCount} times',
                                  style: AppTypography.bodySmall,
                                ),
                              ],
                            ),
                            if (item.brand != null) ...[
                              const SizedBox(height: 2),
                              Text(item.brand!, style: AppTypography.bodySmall),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Actions
                    Column(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.check_circle_outline,
                            color: AppColors.success,
                          ),
                          onPressed: () => _resetItem(item),
                          tooltip: 'Mark as clean',
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              )
              .animate()
              .fadeIn(
                delay: Duration(milliseconds: 50 * index),
                duration: 300.ms,
              )
              .slideX(begin: 0.05, end: 0),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child:
          Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.celebration,
                      size: 64,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text('All clean!', style: AppTypography.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'No items need washing right now',
                    style: AppTypography.bodyMedium,
                  ),
                ],
              )
              .animate()
              .fadeIn(duration: 400.ms)
              .scale(begin: const Offset(0.9, 0.9), end: const Offset(1, 1)),
    );
  }

  void _resetItem(ClothingItem item) {
    item.resetFromLaundry();
    _loadLaundryItems(); // Refresh the list

    context.showSnackBarNow(
      SnackBar(
        content: Text('${item.category.label} marked as clean'),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _confirmResetAll() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Reset All Laundry'),
        content: const Text(
          'Mark all items as clean? This will reset wear counts and return them to your wardrobe.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _resetAllLaundry();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            child: const Text('Reset All'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetAllLaundry() async {
    final count = _laundryItems.length;
    await DatabaseService.resetLaundry();
    await AnalyticsService.trackLaundryReset(count);
    _loadLaundryItems(); // Refresh the list

    if (!mounted) return;
    context.showSnackBarNow(
      const SnackBar(
        content: Text('All laundry items reset!'),
        backgroundColor: AppColors.success,
      ),
    );
  }
}
