import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../models/clothing_item.dart';
import '../../../services/database_service.dart';
import '../../../services/tour_service.dart';
import '../../onboarding/screens/wardrobe_setup_screen.dart';
import 'item_detail_screen.dart';

class WardrobeScreen extends ConsumerStatefulWidget {
  const WardrobeScreen({super.key});

  @override
  ConsumerState<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends ConsumerState<WardrobeScreen> {
  String _searchQuery = '';
  ClothingCategory? _selectedCategory;
  String _sortBy = 'newest'; // newest, oldest, most_worn
  bool _showFavoritesOnly = false;
  List<ClothingItem> _allItems = [];
  final GlobalKey _addFabKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadItems();
    // Show 'add first item' tip once, only when wardrobe is empty
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      TourService.instance.showTipIfNeeded(
        AppTip.addFirstItem,
        context,
        targetKey: _addFabKey,
        condition: () => _allItems.isEmpty,
      );
    });
  }

  void _loadItems() {
    setState(() {
      _allItems = DatabaseService.getAllClothingItems();
    });
  }

  List<ClothingItem> get _filteredItems {
    var items = _allItems; // Start with all items

    // Filter by search
    if (_searchQuery.isNotEmpty) {
      items = items.where((item) {
        final brand = item.brand?.toLowerCase() ?? '';
        final notes = item.notes?.toLowerCase() ?? '';
        return brand.contains(_searchQuery.toLowerCase()) ||
            notes.contains(_searchQuery.toLowerCase());
      }).toList();
    }

    // Filter by category
    if (_selectedCategory != null) {
      items = items
          .where((item) => item.category == _selectedCategory)
          .toList();
    }

    // Filter by favorites
    if (_showFavoritesOnly) {
      items = items.where((item) => item.isFavorite).toList();
    }

    // Sort
    switch (_sortBy) {
      case 'newest':
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case 'oldest':
        items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;
      case 'most_worn':
        items.sort((a, b) => b.wearCount.compareTo(a.wearCount));
        break;
    }

    return items;
  }

  void _addNewItem() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const WardrobeSetupScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Reload items every time screen builds to update laundry icons
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadItems();
      }
    });

    return Scaffold(
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (value) => setState(() => _searchQuery = value),
              style: AppTypography.bodyLarge,
              decoration: InputDecoration(
                hintText: 'Search by brand or notes...',
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.textTertiary,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.clear,
                          color: AppColors.textTertiary,
                        ),
                        onPressed: () => setState(() => _searchQuery = ''),
                      )
                    : null,
              ),
            ),
          ).animate().fadeIn(duration: 300.ms),

          // Category Filter
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                // Favorites filter chip
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(
                      _showFavoritesOnly
                          ? Icons.favorite
                          : Icons.favorite_border,
                      size: 16,
                      color: _showFavoritesOnly
                          ? Colors.white
                          : AppColors.error,
                    ),
                    label: const Text('Favorites'),
                    selected: _showFavoritesOnly,
                    onSelected: (_) => setState(
                      () => _showFavoritesOnly = !_showFavoritesOnly,
                    ),
                    selectedColor: AppColors.error,
                    backgroundColor: AppColors.surface,
                    labelStyle: AppTypography.labelMedium.copyWith(
                      color: _showFavoritesOnly
                          ? Colors.white
                          : AppColors.textSecondary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: _showFavoritesOnly
                            ? AppColors.error
                            : AppColors.surfaceBorder,
                      ),
                    ),
                  ),
                ),
                _buildCategoryChip(null, 'All'),
                ...ClothingCategory.values.map(
                  (cat) => _buildCategoryChip(cat, cat.label),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 100.ms, duration: 300.ms),

          const SizedBox(height: 8),

          // Sort & Count Row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_filteredItems.length} items',
                  style: AppTypography.bodySmall,
                ),
                PopupMenuButton<String>(
                  initialValue: _sortBy,
                  onSelected: (value) => setState(() => _sortBy = value),
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'newest',
                      child: Text('Newest first'),
                    ),
                    const PopupMenuItem(
                      value: 'oldest',
                      child: Text('Oldest first'),
                    ),
                    const PopupMenuItem(
                      value: 'most_worn',
                      child: Text('Most worn'),
                    ),
                  ],
                  child: Row(
                    children: [
                      const Icon(
                        Icons.sort,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _sortBy == 'newest'
                            ? 'Newest'
                            : _sortBy == 'oldest'
                            ? 'Oldest'
                            : 'Most worn',
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Items Grid
          Expanded(
            child: _filteredItems.isEmpty
                ? _buildEmptyState()
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.75,
                        ),
                    itemCount: _filteredItems.length,
                    itemBuilder: (context, index) {
                      return _buildItemCard(_filteredItems[index], index);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton:
          FloatingActionButton.extended(
                key: _addFabKey,
                heroTag: 'wardrobe_add_item_fab',
                onPressed: _addNewItem,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Item'),
                backgroundColor: AppColors.accent,
              )
              .animate()
              .fadeIn(delay: 300.ms)
              .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1)),
    );
  }

  Widget _buildCategoryChip(ClothingCategory? category, String label) {
    final isSelected = _selectedCategory == category;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _selectedCategory = category),
        selectedColor: AppColors.accent,
        backgroundColor: AppColors.surface,
        labelStyle: AppTypography.labelMedium.copyWith(
          color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected ? AppColors.accent : AppColors.surfaceBorder,
          ),
        ),
      ),
    );
  }

  Widget _buildItemCard(ClothingItem item, int index) {
    return GestureDetector(
      onTap: () => _openItemDetail(item),
      onDoubleTap: () => _toggleFavorite(item),
      child:
          Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Image
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(15),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              File(item.imagePath),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stack) =>
                                  Container(
                                    color: AppColors.surface,
                                    child: const Icon(
                                      Icons.broken_image,
                                      color: AppColors.textTertiary,
                                    ),
                                  ),
                            ),
                            // Wear count badge
                            if (item.wearCount > 0)
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.repeat,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${item.wearCount}',
                                        style: AppTypography.bodySmall.copyWith(
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            // Laundry indicator
                            if (item.inLaundry || item.needsLaundry)
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppColors.warning.withValues(
                                      alpha: 0.9,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.local_laundry_service,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            // Favorite indicator
                            if (item.isFavorite)
                              Positioned(
                                bottom: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.favorite,
                                    size: 14,
                                    color: AppColors.error,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    // Info
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (item.dominantColor != null)
                                Container(
                                  width: 14,
                                  height: 14,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: _hexToColor(item.dominantColor!),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.surfaceBorder,
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Text(
                                  item.category.label,
                                  style: AppTypography.labelMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (item.brand != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.brand!,
                              style: AppTypography.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              )
              .animate()
              .fadeIn(
                delay: Duration(milliseconds: 50 * index),
                duration: 300.ms,
              )
              .scale(begin: const Offset(0.95, 0.95), end: const Offset(1, 1)),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.checkroom_outlined,
              size: 64,
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            _searchQuery.isNotEmpty || _selectedCategory != null
                ? 'No items found'
                : 'Your wardrobe is empty',
            style: AppTypography.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            _searchQuery.isNotEmpty || _selectedCategory != null
                ? 'Try adjusting your filters'
                : 'Add some clothes to get started',
            style: AppTypography.bodyMedium,
          ),
        ],
      ).animate().fadeIn(duration: 400.ms),
    );
  }

  Color _hexToColor(String hex) {
    hex = hex.replaceFirst('#', '');
    if (hex.length == 6) {
      hex = 'FF$hex';
    }
    return Color(int.parse(hex, radix: 16));
  }

  void _toggleFavorite(ClothingItem item) {
    setState(() {
      item.isFavorite = !item.isFavorite;
      item.save();
    });
  }

  void _openItemDetail(ClothingItem item) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => ItemDetailScreen(item: item)),
        )
        .then((_) => _loadItems()); // Reload items after returning
  }
}
