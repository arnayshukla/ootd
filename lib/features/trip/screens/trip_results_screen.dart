import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../models/clothing_item.dart';
import '../../../../models/outfit.dart';
import '../../../../models/user_profile.dart';
import '../../../../services/analytics_service.dart';
import '../../../../services/database_service.dart';
import '../../../../services/llm_trip_service.dart';
import '../../outfit/widgets/outfit_card.dart';
import '../../wardrobe/screens/item_detail_screen.dart';
import '../../wardrobe/widgets/clothing_item_card.dart';

class TripResultsScreen extends ConsumerStatefulWidget {
  final String destination;
  final String occasion;
  final String startDate;
  final String endDate;
  final String customInstructions;

  const TripResultsScreen({
    super.key,
    required this.destination,
    required this.occasion,
    required this.startDate,
    required this.endDate,
    required this.customInstructions,
  });

  @override
  ConsumerState<TripResultsScreen> createState() => _TripResultsScreenState();
}

class _TripResultsScreenState extends ConsumerState<TripResultsScreen> {
  bool _isLoading = true;
  String? _error;

  List<ClothingItem> _packingList = [];
  List<Map<String, dynamic>> _outfits = [];

  // Used for checklist state
  final Set<String> _packedItemIds = {};
  final Set<int> _savedOutfitIndices = {}; // Added

  @override
  void initState() {
    super.initState();
    _generateTripPlan();
  }

  Future<void> _generateTripPlan() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final wardrobe = DatabaseService.getAllClothingItems();
      final profile =
          await DatabaseService.getUserProfile() ??
          UserProfile(
            name: 'Traveler',
            age: 0,
            height: 0,
            weight: 0,
            onboardingComplete: true,
          );

      final result = await LLMTripService.generateTripPacking(
        destination: widget.destination,
        occasion: widget.occasion,
        startDate: widget.startDate,
        endDate: widget.endDate,
        wardrobe: wardrobe,
        customInstructions: widget.destination != ''
            ? 'Destination: ${widget.destination}. ${widget.customInstructions}'
            : widget.customInstructions,
        gender: profile.gender?.label,
        age: profile.age > 0 ? profile.age : null,
        height: profile.height > 0 ? profile.height : null,
        weight: profile.weight > 0 ? profile.weight : null,
      );

      if (mounted) {
        setState(() {
          _packingList = List<ClothingItem>.from(result['packingList']);
          _outfits = List<Map<String, dynamic>>.from(result['outfits']);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _togglePacked(String itemId) {
    setState(() {
      if (_packedItemIds.contains(itemId)) {
        _packedItemIds.remove(itemId);
      } else {
        _packedItemIds.add(itemId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return _buildLoadingScreen();
    if (_error != null) return _buildErrorScreen();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Trip Plan'),
              Text(
                '${widget.destination} • ${_packingList.length} items',
                style: AppTypography.bodySmall.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          ),
          bottom: TabBar(
            indicatorColor: context.accentColor,
            labelColor: context.accentColor,
            unselectedLabelColor: context.colors.textSecondary,
            tabs: const [
              Tab(text: 'Packing List', icon: Icon(Icons.checklist)),
              Tab(text: 'Outfits', icon: Icon(Icons.style)),
            ],
          ),
        ),
        body: TabBarView(
          children: [_buildPackingListTab(), _buildOutfitsTab()],
        ),
      ),
    );
  }

  Widget _buildLoadingScreen() {
    return Scaffold(
      appBar: AppBar(title: const Text('Planning your trip...')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              'Analyzing wardrobe for ${widget.destination}...',
              style: AppTypography.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Checking weather and generating outfits',
              style: AppTypography.bodySmall.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Scaffold(
      appBar: AppBar(title: const Text('Trip Plan')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: AppColors.error),
            const SizedBox(height: 24),
            Text(
              'Oops! Something went wrong.',
              style: AppTypography.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Unknown error',
              style: AppTypography.bodyMedium.copyWith(color: AppColors.error),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: _generateTripPlan,
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPackingListTab() {
    if (_packingList.isEmpty) {
      return const Center(child: Text('No items to pack.'));
    }

    // Group items by category (e.g. Tops, Bottoms, Shoes)
    final groupedItems = <String, List<ClothingItem>>{};
    for (final item in _packingList) {
      final category = item.category.label;
      groupedItems.putIfAbsent(category, () => []).add(item);
    }

    // Sort categories (Tops -> Bottoms -> Outerwear -> Footwear...)
    final sortedCategories = groupedItems.keys.toList()
      ..sort((a, b) {
        const order = [
          'Top',
          'Bottom',
          'Outerwear',
          'Dress',
          'Footwear',
          'Accessory',
        ];
        final indexA = order.indexOf(a);
        final indexB = order.indexOf(b);
        if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
        if (indexA != -1) return -1;
        if (indexB != -1) return 1;
        return a.compareTo(b);
      });

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: sortedCategories.length,
      itemBuilder: (context, index) {
        final category = sortedCategories[index];
        final items = groupedItems[category]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Text(
                '$category (${items.length})',
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: context.accentColor,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.75,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final item = items[i];
                  final isPacked = _packedItemIds.contains(item.id);
                  return ClothingItemCard(
                    item: item,
                    index: i,
                    isPacked: isPacked,
                    onTap: () => _togglePacked(item.id),
                    onDoubleTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ItemDetailScreen(item: item),
                        ),
                      ).then((_) {
                        if (mounted) setState(() {});
                      });
                    },
                  );
                },
              ),
            ),
            if (index < sortedCategories.length - 1)
              Divider(
                height: 32,
                indent: 24,
                endIndent: 24,
                color: context.colors.surfaceBorder,
              ),
          ],
        );
      },
    );
  }

  Future<void> _saveOutfit(
    int index,
    List<ClothingItem> items,
    String name,
    Map<String, dynamic>? reasoningObj,
  ) async {
    if (_savedOutfitIndices.contains(index)) return;

    final outfit = Outfit(
      itemIds: items.map((item) => item.id).toList(),
      occasionIndex: OccasionType.casual.index, // Default fallback
      timeOfDayIndex: TimeOfDayType.morning.index,
      aiGenerated: true,
      name: name,
      aiFormula: reasoningObj?['layering_strategy'] ?? '',
      aiOccasionFit:
          reasoningObj?['activity_fit'] ?? reasoningObj?['occasion_fit'],
      aiSilhouetteLogic: reasoningObj?['climate_fit'],
      aiColorLogic: reasoningObj?['layering_strategy'],
      aiComfortPracticality: reasoningObj?['styling_tips'],
    );

    await DatabaseService.saveOutfit(outfit);
    await AnalyticsService.trackOutfitSaved(
      occasion: widget.occasion,
      itemCount: items.length,
    );

    if (mounted) {
      setState(() => _savedOutfitIndices.add(index));
      context.showSnackBarNow(
        const SnackBar(
          content: Text('Outfit saved to Wardrobe!'),
          backgroundColor: AppColors.success,
          duration: Duration(milliseconds: 1000),
        ),
      );
    }
  }

  Widget _buildOutfitsTab() {
    if (_outfits.isEmpty) {
      return const Center(child: Text('No outfits generated.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _outfits.length,
      itemBuilder: (context, index) {
        final outfitMap = _outfits[index];
        final List<ClothingItem> items = outfitMap['items'];
        final String name = outfitMap['name'] ?? 'Outfit ${index + 1}';

        final reasoningObj = outfitMap['reasoningObj'] as Map<String, dynamic>?;

        final isSaved = _savedOutfitIndices.contains(index);

        return Column(
          children: [
            OutfitCard(
              items: items,
              name: name,
              occasionFit:
                  reasoningObj?['activity_fit'] ??
                  reasoningObj?['occasion_fit'],
              silhouetteLogic: reasoningObj?['climate_fit'],
              colorLogic: reasoningObj?['layering_strategy'],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isSaved
                    ? null
                    : () => _saveOutfit(index, items, name, reasoningObj),
                icon: Icon(
                  isSaved ? Icons.check_circle : Icons.bookmark_add_outlined,
                  size: 18,
                ),
                label: Text(isSaved ? 'Saved to Wardrobe' : 'Save Outfit'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  backgroundColor: isSaved
                      ? context.colors.surfaceLight
                      : context.accentColor,
                  foregroundColor: isSaved
                      ? context.colors.textSecondary
                      : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}
