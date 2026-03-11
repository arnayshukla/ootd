import 'package:flutter/foundation.dart' show debugPrint;
import 'package:hive_flutter/hive_flutter.dart';
import '../models/user_profile.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import '../core/constants/app_constants.dart';
import 'sync_service.dart';

/// Database service for managing local storage with Hive
class DatabaseService {
  static late Box<UserProfile> _userProfileBox;
  static late Box<ClothingItem> _clothingItemsBox;
  static late Box<Outfit> _outfitsBox;

  // Public getters for value listenable builders
  static Box<Outfit> get outfitBox => _outfitsBox;

  static const String _userProfileKey = 'current_user';

  /// Opens a Hive box, recovering silently if the stored binary data is
  /// incompatible with the current adapter (e.g. new non-nullable fields
  /// added in a model update). In that case the box is deleted and reopened
  /// empty — the user loses local data for that box but the app stays alive.
  static Future<Box<T>> _safeOpenBox<T>(String boxName) async {
    try {
      return await Hive.openBox<T>(boxName);
    } catch (e) {
      debugPrint('[DatabaseService] "$boxName" schema mismatch — clearing: $e');
      try {
        await Hive.deleteBoxFromDisk(boxName);
      } catch (_) {
        // Some box files (.lock, .hive) may not exist — ignore.
      }
      return Hive.openBox<T>(boxName);
    }
  }

  /// Initialize all Hive boxes
  static Future<void> init() async {
    _userProfileBox = await _safeOpenBox<UserProfile>(
      AppConstants.userProfileBox,
    );
    _clothingItemsBox = await _safeOpenBox<ClothingItem>(
      AppConstants.clothingItemsBox,
    );
    _outfitsBox = await _safeOpenBox<Outfit>(AppConstants.outfitsBox);
  }

  // ==================== User Profile ====================

  /// Get current user profile
  static Future<UserProfile?> getUserProfile() async {
    return _userProfileBox.get(_userProfileKey);
  }

  /// Save user profile
  static Future<void> saveUserProfile(UserProfile profile) async {
    await _userProfileBox.put(_userProfileKey, profile);
  }

  /// Check if onboarding is complete
  static bool isOnboardingComplete() {
    final profile = _userProfileBox.get(_userProfileKey);
    return profile?.onboardingComplete ?? false;
  }

  // ==================== Clothing Items ====================

  /// Get all clothing items
  static List<ClothingItem> getAllClothingItems() {
    return _clothingItemsBox.values.toList();
  }

  /// Get clothing items by category
  static List<ClothingItem> getItemsByCategory(int categoryIndex) {
    return _clothingItemsBox.values
        .where((item) => item.categoryIndex == categoryIndex)
        .toList();
  }

  /// Get available items (not in laundry)
  static List<ClothingItem> getAvailableItems() {
    return _clothingItemsBox.values.where((item) => item.isAvailable).toList();
  }

  /// Get items in laundry
  static List<ClothingItem> getLaundryItems() {
    // Get profile directly from box (synchronous)
    final profile = _userProfileBox.get(_userProfileKey);
    final threshold = profile?.defaultLaundryThreshold ?? 5;

    return _clothingItemsBox.values
        .where((item) => item.inLaundry || item.wearCount >= threshold)
        .toList();
  }

  /// Get single clothing item by ID
  static ClothingItem? getClothingItem(String id) {
    try {
      return _clothingItemsBox.values.firstWhere((item) => item.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Save clothing item
  static Future<void> saveClothingItem(
    ClothingItem item, {
    bool skipSync = false,
  }) async {
    await _clothingItemsBox.put(item.id, item);
    // Fire-and-forget sync to cloud (skip during restore to avoid loops)
    if (!skipSync) {
      SyncService.syncSingleItem(item);
    }
  }

  /// Delete clothing item
  static Future<void> deleteClothingItem(String id) async {
    await _clothingItemsBox.delete(id);
    // Fire-and-forget sync deletion to cloud
    SyncService.markItemDeleted(id);
  }

  /// Reset all laundry items
  static Future<void> resetLaundry() async {
    final laundryItems = getLaundryItems();
    for (final item in laundryItems) {
      item.resetFromLaundry();
    }
  }

  /// Get clothing items count
  static int getClothingItemsCount() {
    return _clothingItemsBox.length;
  }

  /// Get favorite clothing items
  static List<ClothingItem> getFavoriteClothingItems() {
    return _clothingItemsBox.values.where((item) => item.isFavorite).toList();
  }

  // ==================== Outfits ====================

  /// Get all outfits
  static List<Outfit> getAllOutfits() {
    return _outfitsBox.values.toList();
  }

  /// Get outfits by occasion
  static List<Outfit> getOutfitsByOccasion(int occasionIndex) {
    return _outfitsBox.values
        .where((outfit) => outfit.occasionIndex == occasionIndex)
        .toList();
  }

  /// Get favorite outfits
  static List<Outfit> getFavoriteOutfits() {
    return _outfitsBox.values.where((outfit) => outfit.isFavorite).toList();
  }

  /// Get single outfit by ID
  static Outfit? getOutfit(String id) {
    try {
      return _outfitsBox.values.firstWhere((outfit) => outfit.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Save outfit
  static Future<void> saveOutfit(Outfit outfit, {bool skipSync = false}) async {
    await _outfitsBox.put(outfit.id, outfit);
    // Fire-and-forget sync to cloud (skip during restore to avoid loops)
    if (!skipSync) {
      SyncService.syncSingleOutfit(outfit);
    }
  }

  /// Delete outfit
  static Future<void> deleteOutfit(String id) async {
    await _outfitsBox.delete(id);
    // Fire-and-forget sync deletion to cloud (mark as deleted)
    // Note: Outfits don't have a separate markDeleted endpoint yet
  }

  /// Get outfit count since last worn for a specific outfit
  static int getOutfitsSinceLastWorn(Outfit outfit) {
    if (outfit.lastWornAt == null) return 999; // Never worn

    return _outfitsBox.values
        .where(
          (o) =>
              o.lastWornAt != null &&
              o.lastWornAt!.isAfter(outfit.lastWornAt!) &&
              o.id != outfit.id,
        )
        .length;
  }

  // ==================== Search & Filter ====================

  /// Search clothing items by brand or notes
  static List<ClothingItem> searchClothingItems(String query) {
    final lowerQuery = query.toLowerCase();
    return _clothingItemsBox.values.where((item) {
      final brand = item.brand?.toLowerCase() ?? '';
      final notes = item.notes?.toLowerCase() ?? '';
      return brand.contains(lowerQuery) || notes.contains(lowerQuery);
    }).toList();
  }

  /// Filter clothing items
  static List<ClothingItem> filterClothingItems({
    int? categoryIndex,
    int? styleIndex,
    int? materialIndex,
    bool? inLaundry,
  }) {
    return _clothingItemsBox.values.where((item) {
      if (categoryIndex != null && item.categoryIndex != categoryIndex) {
        return false;
      }
      if (styleIndex != null && item.styleIndex != styleIndex) {
        return false;
      }
      if (materialIndex != null && item.materialIndex != materialIndex) {
        return false;
      }
      if (inLaundry != null && item.inLaundry != inLaundry) {
        return false;
      }
      return true;
    }).toList();
  }

  // ==================== Cleanup ====================

  /// Clear all data
  static Future<void> clearAllData() async {
    await _userProfileBox.clear();
    await _clothingItemsBox.clear();
    await _outfitsBox.clear();
  }

  /// Legacy alias
  static Future<void> clearAll() async {
    await clearAllData();
  }
}
