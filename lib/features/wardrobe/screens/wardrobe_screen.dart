import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/editorial_ui.dart';
import '../../../models/clothing_item.dart';
import '../../../services/database_service.dart';
import '../../../services/color_service.dart';
import '../../../services/tour_service.dart';
import '../../../main.dart';
import '../../onboarding/screens/wardrobe_setup_screen.dart';
import 'wardrobe_import_screen.dart';
import '../widgets/clothing_item_card.dart';
import 'item_detail_screen.dart';
import 'settings_screen.dart';
import '../../laundry/screens/laundry_screen.dart';
import '../../studio/application/studio_controller.dart';
import '../../studio/screens/studio_screen.dart';

class WardrobeScreen extends ConsumerStatefulWidget {
  const WardrobeScreen({super.key});

  @override
  ConsumerState<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends ConsumerState<WardrobeScreen> {
  String _searchQuery = '';
  ClothingCategory? _selectedCategory;
  String _sortBy = 'newest';
  bool _showFavoritesOnly = false;
  bool _showLaundryOnly = false;
  StyleType? _selectedStyle;
  String? _selectedColor;
  List<ClothingItem> _allItems = [];
  late final GlobalKey _addFabKey;

  @override
  void initState() {
    super.initState();
    _addFabKey = TourService.instance.addItemFabKey;
    _loadItems();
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

    if (_showLaundryOnly) {
      items = items
          .where((item) => item.inLaundry || item.needsLaundry)
          .toList();
    }

    if (_selectedStyle != null) {
      items = items.where((item) => item.style == _selectedStyle).toList();
    }

    if (_selectedColor != null) {
      items = items
          .where(
            (item) =>
                ColorService.safeColorName(item.dominantColor) ==
                _selectedColor,
          )
          .toList();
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
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => AppConstants.enableNewWardrobeImport
                ? const WardrobeImportScreen(entryPoint: 'wardrobe')
                : const WardrobeSetupScreen(),
          ),
        )
        .then((_) => _loadItems());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            EditorialHeader(
              eyebrow: 'Your closet',
              title: 'Your wardrobe',
              subtitle:
                  '${_allItems.length} pieces · ${DatabaseService.getLaundryItems().length} waiting for laundry',
              action: IconButton(
                tooltip: 'Settings',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                icon: const Icon(Icons.tune),
              ),
            ),
            if (DatabaseService.getLaundryItems().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: PaperCard(
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LaundryScreen()),
                    );
                    _loadItems();
                  },
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  color: AppColors.butter.withValues(alpha: .65),
                  child: Row(
                    children: [
                      const Icon(Icons.local_laundry_service_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${DatabaseService.getLaundryItems().length} pieces need a refresh',
                          style: AppTypography.labelLarge,
                        ),
                      ),
                      const Icon(Icons.arrow_forward, size: 18),
                    ],
                  ),
                ),
              ),
            // Search Bar
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (value) => setState(() => _searchQuery = value),
                style: AppTypography.bodyLarge,
                decoration: InputDecoration(
                  hintText: 'Search by brand or notes...',
                  prefixIcon: Icon(
                    Icons.search,
                    color: context.colors.textTertiary,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.clear,
                            color: context.colors.textTertiary,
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
                      showCheckmark:
                          false, // prevent tick overlapping heart icon
                      onSelected: (_) => setState(
                        () => _showFavoritesOnly = !_showFavoritesOnly,
                      ),
                      selectedColor: AppColors.error,
                      backgroundColor: context.colors.surface,
                      labelStyle: AppTypography.labelMedium.copyWith(
                        color: _showFavoritesOnly
                            ? Colors.white
                            : context.colors.textSecondary,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: _showFavoritesOnly
                              ? AppColors.error
                              : context.colors.surfaceBorder,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: const Icon(
                        Icons.local_laundry_service_outlined,
                        size: 16,
                      ),
                      label: const Text('Laundry'),
                      selected: _showLaundryOnly,
                      onSelected: (value) =>
                          setState(() => _showLaundryOnly = value),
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
                        Icon(
                          Icons.sort,
                          size: 18,
                          color: context.colors.textSecondary,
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

            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  PopupMenuButton<String?>(
                    tooltip: 'Filter by colour',
                    initialValue: _selectedColor,
                    onSelected: (value) =>
                        setState(() => _selectedColor = value),
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: null,
                        child: Text('Any colour'),
                      ),
                      ..._allItems
                          .map(
                            (item) =>
                                ColorService.safeColorName(item.dominantColor),
                          )
                          .where((name) => name != 'Unknown')
                          .toSet()
                          .map(
                            (name) =>
                                PopupMenuItem(value: name, child: Text(name)),
                          ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Chip(
                        avatar: const Icon(Icons.palette_outlined, size: 16),
                        label: Text(_selectedColor ?? 'Any colour'),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Any style'),
                      selected: _selectedStyle == null,
                      onSelected: (_) => setState(() => _selectedStyle = null),
                    ),
                  ),
                  ...StyleType.values.map(
                    (style) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(style.label),
                        selected: _selectedStyle == style,
                        onSelected: (_) =>
                            setState(() => _selectedStyle = style),
                      ),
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
      ),
      floatingActionButton: KeyedSubtree(
        key: _addFabKey,
        child:
            FloatingActionButton.extended(
                  heroTag: 'wardrobe_add_item_fab',
                  onPressed: _addNewItem,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Item'),
                  backgroundColor: context.accentColor,
                )
                .animate()
                .fadeIn(delay: 300.ms)
                .scale(begin: const Offset(0.8, 0.8), end: const Offset(1, 1)),
      ),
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
        selectedColor: context.accentColor,
        backgroundColor: context.colors.surface,
        showCheckmark: true,
        checkmarkColor: Colors.white,
        labelStyle: AppTypography.labelMedium.copyWith(
          color: isSelected ? Colors.white : context.colors.textSecondary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected
                ? context.accentColor
                : context.colors.surfaceBorder,
          ),
        ),
      ),
    );
  }

  Widget _buildItemCard(ClothingItem item, int index) {
    return ClothingItemCard(
      item: item,
      index: index,
      onTap: () => _openItemDetail(item),
      onDoubleTap: () => _toggleFavorite(item),
      onLongPress: () => _buildLookAround(item),
    );
  }

  Future<void> _buildLookAround(ClothingItem item) async {
    await ref.read(studioControllerProvider.notifier).startFresh(anchor: item);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StudioScreen()),
    );
    if (mounted) _loadItems();
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.colors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.checkroom_outlined,
              size: 64,
              color: context.colors.textTertiary,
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
        .then((result) {
          if (result != null && result is Map<String, dynamic>) {
            if (result['deleted'] == true && result['item'] != null) {
              final ClothingItem deletedItem = result['item'];

              final messenger = rootScaffoldMessengerKey.currentState;
              if (messenger != null) {
                messenger.clearSnackBars();

                final snackBar = SnackBar(
                  content: const Text('Item deleted'),
                  backgroundColor: AppColors.info,
                  duration: const Duration(
                    days: 365,
                  ), // Let our manual timer handle it
                  behavior: SnackBarBehavior.floating,
                  action: SnackBarAction(
                    label: 'Undo',
                    textColor: Colors.white,
                    onPressed: () {
                      DatabaseService.saveClothingItem(deletedItem);
                      _loadItems(); // reload immediately on undo
                      messenger.hideCurrentSnackBar();
                    },
                  ),
                );

                messenger.showSnackBar(snackBar);

                // Manually dismiss the snackbar after 4 seconds to bypass the broken Flutter timer
                Future.delayed(const Duration(seconds: 4), () {
                  if (mounted) {
                    messenger.hideCurrentSnackBar();
                  }
                });
              }
            }
          }
          _loadItems(); // Always reload items after returning (catches edits too)
        });
  }
}
