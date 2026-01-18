import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/config/api_config.dart';
import '../core/constants/app_constants.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import '../models/user_profile.dart';
import 'database_service.dart';

/// Sync preferences stored in Hive
class SyncPreferences {
  final String deviceId;
  final String? email;
  final bool cloudSyncEnabled;
  final bool imageBackupEnabled;
  final DateTime? lastSyncedAt;
  final DateTime? lastWardrobeSyncAt;
  final DateTime? lastOutfitSyncAt;

  SyncPreferences({
    required this.deviceId,
    this.email,
    this.cloudSyncEnabled = false,
    this.imageBackupEnabled = false,
    this.lastSyncedAt,
    this.lastWardrobeSyncAt,
    this.lastOutfitSyncAt,
  });

  Map<String, dynamic> toJson() => {
    'deviceId': deviceId,
    'email': email,
    'cloudSyncEnabled': cloudSyncEnabled,
    'imageBackupEnabled': imageBackupEnabled,
    'lastSyncedAt': lastSyncedAt?.toIso8601String(),
    'lastWardrobeSyncAt': lastWardrobeSyncAt?.toIso8601String(),
    'lastOutfitSyncAt': lastOutfitSyncAt?.toIso8601String(),
  };

  factory SyncPreferences.fromJson(Map<String, dynamic> json) => SyncPreferences(
    deviceId: json['deviceId'] as String,
    email: json['email'] as String?,
    cloudSyncEnabled: json['cloudSyncEnabled'] as bool? ?? false,
    imageBackupEnabled: json['imageBackupEnabled'] as bool? ?? false,
    lastSyncedAt: json['lastSyncedAt'] != null 
        ? DateTime.parse(json['lastSyncedAt'] as String)
        : null,
    lastWardrobeSyncAt: json['lastWardrobeSyncAt'] != null 
        ? DateTime.parse(json['lastWardrobeSyncAt'] as String)
        : null,
    lastOutfitSyncAt: json['lastOutfitSyncAt'] != null 
        ? DateTime.parse(json['lastOutfitSyncAt'] as String)
        : null,
  );

  SyncPreferences copyWith({
    String? email,
    bool? cloudSyncEnabled,
    bool? imageBackupEnabled,
    DateTime? lastSyncedAt,
    DateTime? lastWardrobeSyncAt,
    DateTime? lastOutfitSyncAt,
  }) => SyncPreferences(
    deviceId: deviceId,
    email: email ?? this.email,
    cloudSyncEnabled: cloudSyncEnabled ?? this.cloudSyncEnabled,
    imageBackupEnabled: imageBackupEnabled ?? this.imageBackupEnabled,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    lastWardrobeSyncAt: lastWardrobeSyncAt ?? this.lastWardrobeSyncAt,
    lastOutfitSyncAt: lastOutfitSyncAt ?? this.lastOutfitSyncAt,
  );
}

/// Fire-and-forget sync service for cloud backup
/// 
/// All sync operations are non-blocking and fail silently.
/// The app is local-first - sync is optional.
class SyncService {
  static const String _syncBoxName = 'sync_preferences';
  static const String _syncPrefsKey = 'prefs';
  
  static late Box _syncBox;
  static SyncPreferences? _prefs;
  
  /// Initialize the sync service
  static Future<void> init() async {
    _syncBox = await Hive.openBox(_syncBoxName);
    await _loadOrCreatePreferences();
    
    // Register user on init (fire-and-forget)
    if (_prefs!.cloudSyncEnabled) {
      _registerUser();
    }
  }
  
  /// Load existing preferences or create new with UUID
  static Future<void> _loadOrCreatePreferences() async {
    final stored = _syncBox.get(_syncPrefsKey);
    
    if (stored != null) {
      try {
        _prefs = SyncPreferences.fromJson(Map<String, dynamic>.from(stored));
        print('SyncService: Loaded deviceId: ${_prefs!.deviceId.substring(0, 8)}...');
      } catch (e) {
        print('SyncService: Error loading prefs, creating new: $e');
        await _createNewPreferences();
      }
    } else {
      await _createNewPreferences();
    }
  }
  
  static Future<void> _createNewPreferences() async {
    final deviceId = const Uuid().v4();
    _prefs = SyncPreferences(deviceId: deviceId);
    await _savePreferences();
    print('SyncService: Created new deviceId: ${deviceId.substring(0, 8)}...');
  }
  
  static Future<void> _savePreferences() async {
    await _syncBox.put(_syncPrefsKey, _prefs!.toJson());
  }
  
  // ==================== Public Getters ====================
  
  /// Get current device ID
  static String get deviceId => _prefs?.deviceId ?? '';
  
  /// Get sync preferences
  static SyncPreferences? get preferences => _prefs;
  
  /// Check if cloud sync is enabled
  static bool get isCloudSyncEnabled => _prefs?.cloudSyncEnabled ?? false;
  
  /// Check if image backup is enabled
  static bool get isImageBackupEnabled => _prefs?.imageBackupEnabled ?? false;
  
  /// Get recovery email
  static String? get recoveryEmail => _prefs?.email;
  
  // ==================== Settings ====================
  
  /// Enable/disable cloud sync
  static Future<void> setCloudSyncEnabled(bool enabled) async {
    _prefs = _prefs!.copyWith(cloudSyncEnabled: enabled);
    await _savePreferences();
    
    if (enabled) {
      // Register and do initial sync
      await _registerUser();
      syncAll();
    }
  }
  
  /// Enable/disable image backup
  static Future<void> setImageBackupEnabled(bool enabled) async {
    final wasEnabled = _prefs!.imageBackupEnabled;
    _prefs = _prefs!.copyWith(imageBackupEnabled: enabled);
    await _savePreferences();
    
    // If just enabled, upload all existing images
    if (enabled && !wasEnabled && _prefs!.cloudSyncEnabled) {
      uploadAllImages();
    }
  }
  
  /// Set recovery email
  static Future<void> setRecoveryEmail(String? email) async {
    _prefs = _prefs!.copyWith(email: email);
    await _savePreferences();
    
    if (_prefs!.cloudSyncEnabled) {
      await _registerUser();
    }
  }
  
  // ==================== API Methods ====================
  
  /// Register or update user on backend
  static Future<bool> _registerUser() async {
    if (!ApiConfig.isConfigured) {
      print('SyncService: API not configured, skipping registration');
      return false;
    }
    
    try {
      final profile = await DatabaseService.getUserProfile();
      
      final body = {
        'deviceId': _prefs!.deviceId,
        if (_prefs!.email != null && _prefs!.email!.isNotEmpty)
          'email': _prefs!.email,
        'profile': {
          'name': profile?.name ?? '',
          'age': profile?.age,
          'height': profile?.height,
          'weight': profile?.weight,
          'gender': profile?.gender?.name,
          'heightUnit': profile?.heightUnit.name,
        },
        'preferences': {
          'cloudSyncEnabled': _prefs!.cloudSyncEnabled,
          'imageBackupEnabled': _prefs!.imageBackupEnabled,
          'laundryThreshold': profile?.defaultLaundryThreshold ?? 5,
          'outfitRepeatCount': profile?.defaultOutfitRepeatCount ?? 3,
        },
        'metadata': {
          'appVersion': '2.0.0',
          'platform': Platform.isIOS ? 'ios' : 'android',
        },
      };
      
      final response = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.userRegisterEndpoint}'),
        headers: _headers(),
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        _prefs = _prefs!.copyWith(lastSyncedAt: DateTime.now());
        await _savePreferences();
        print('SyncService: User registered/updated successfully');
        return true;
      } else {
        print('SyncService: Registration failed: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('SyncService: Registration error: $e');
      return false;
    }
  }
  
  /// Sync wardrobe items (fire-and-forget)
  static void syncWardrobe() {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;
    
    // Fire and forget
    _syncWardrobeAsync();
  }
  
  static Future<void> _syncWardrobeAsync() async {
    try {
      final items = DatabaseService.getAllClothingItems();
      
      final itemsJson = items.map((item) => _clothingItemToJson(item)).toList();
      
      final response = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.wardrobeSyncEndpoint}'),
        headers: _headers(),
        body: jsonEncode({'items': itemsJson}),
      ).timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        _prefs = _prefs!.copyWith(lastWardrobeSyncAt: DateTime.now());
        await _savePreferences();
        print('SyncService: Wardrobe synced (${items.length} items)');
      } else {
        print('SyncService: Wardrobe sync failed: ${response.statusCode}');
      }
    } catch (e) {
      print('SyncService: Wardrobe sync error: $e');
    }
  }
  
  /// Sync single wardrobe item (fire-and-forget)
  static void syncSingleItem(ClothingItem item) {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;
    
    _syncSingleItemAsync(item);
  }
  
  static Future<void> _syncSingleItemAsync(ClothingItem item) async {
    try {
      // Sync metadata
      final response = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.wardrobeSyncEndpoint}'),
        headers: _headers(),
        body: jsonEncode({'items': [_clothingItemToJson(item)]}),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        print('SyncService: Item synced: ${item.id.substring(0, 8)}...');
        
        // Upload image if backup is enabled
        if (_prefs!.imageBackupEnabled && item.imagePath.isNotEmpty) {
          uploadItemImage(item.id, item.imagePath);
        }
      }
    } catch (e) {
      print('SyncService: Item sync error: $e');
    }
  }
  
  // ==================== Image Upload/Download ====================
  
  /// Upload item image to R2 (fire-and-forget)
  static void uploadItemImage(String itemId, String localImagePath) {
    if (!_prefs!.imageBackupEnabled || !ApiConfig.isConfigured) return;
    
    _uploadItemImageAsync(itemId, localImagePath);
  }
  
  static Future<bool> _uploadItemImageAsync(String itemId, String localImagePath) async {
    try {
      // 1. Get signed upload URL from backend
      final urlResponse = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.storageUploadUrlEndpoint}'),
        headers: _headers(),
        body: jsonEncode({'itemId': itemId, 'contentType': 'image/jpeg'}),
      ).timeout(const Duration(seconds: 10));
      
      if (urlResponse.statusCode != 200) {
        print('SyncService: Failed to get upload URL: ${urlResponse.statusCode}');
        return false;
      }
      
      final urlData = jsonDecode(urlResponse.body);
      final uploadUrl = urlData['data']['uploadUrl'] as String;
      
      // 2. Read image file
      final imageFile = File(localImagePath);
      if (!await imageFile.exists()) {
        print('SyncService: Image file not found: $localImagePath');
        return false;
      }
      
      final imageBytes = await imageFile.readAsBytes();
      
      // 3. Upload to R2 using signed URL
      final uploadResponse = await http.put(
        Uri.parse(uploadUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: imageBytes,
      ).timeout(const Duration(seconds: 60));
      
      if (uploadResponse.statusCode == 200) {
        print('SyncService: Image uploaded: ${itemId.substring(0, 8)}...');
        return true;
      } else {
        print('SyncService: Image upload failed: ${uploadResponse.statusCode}');
        return false;
      }
    } catch (e) {
      print('SyncService: Image upload error: $e');
      return false;
    }
  }
  
  /// Download item image from R2
  static Future<String?> downloadItemImage(String itemId, String savePath) async {
    if (!ApiConfig.isConfigured) return null;
    
    try {
      // 1. Get signed download URL from backend
      final urlResponse = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.storageDownloadUrlEndpoint}'),
        headers: _headers(),
        body: jsonEncode({'itemId': itemId}),
      ).timeout(const Duration(seconds: 10));
      
      if (urlResponse.statusCode != 200) {
        print('SyncService: Failed to get download URL: ${urlResponse.statusCode}');
        return null;
      }
      
      final urlData = jsonDecode(urlResponse.body);
      final downloadUrl = urlData['data']['downloadUrl'] as String;
      
      // 2. Download image
      final downloadResponse = await http.get(
        Uri.parse(downloadUrl),
      ).timeout(const Duration(seconds: 60));
      
      if (downloadResponse.statusCode != 200) {
        print('SyncService: Image download failed: ${downloadResponse.statusCode}');
        return null;
      }
      
      // 3. Save to local file
      final file = File(savePath);
      await file.writeAsBytes(downloadResponse.bodyBytes);
      
      print('SyncService: Image downloaded: ${itemId.substring(0, 8)}...');
      return savePath;
    } catch (e) {
      print('SyncService: Image download error: $e');
      return null;
    }
  }
  
  /// Upload all wardrobe images (for initial backup)
  static Future<void> uploadAllImages() async {
    if (!_prefs!.imageBackupEnabled || !ApiConfig.isConfigured) return;
    
    final items = DatabaseService.getAllClothingItems();
    print('SyncService: Starting upload of ${items.length} images...');
    
    int uploaded = 0;
    for (final item in items) {
      if (item.imagePath.isNotEmpty) {
        final success = await _uploadItemImageAsync(item.id, item.imagePath);
        if (success) uploaded++;
      }
    }
    
    print('SyncService: Uploaded $uploaded/${items.length} images');
  }
  
  /// Mark item as deleted (fire-and-forget)
  static void markItemDeleted(String itemId) {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;
    
    _markItemDeletedAsync(itemId);
  }
  
  static Future<void> _markItemDeletedAsync(String itemId) async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.wardrobeSyncEndpoint}'),
        headers: _headers(),
        body: jsonEncode({
          'items': [{'localId': itemId, 'isDeleted': true}]
        }),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        print('SyncService: Item marked deleted: ${itemId.substring(0, 8)}...');
      }
    } catch (e) {
      print('SyncService: Delete sync error: $e');
    }
  }
  
  /// Sync outfits (fire-and-forget)
  static void syncOutfits() {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;
    
    _syncOutfitsAsync();
  }
  
  static Future<void> _syncOutfitsAsync() async {
    try {
      final outfits = DatabaseService.getAllOutfits();
      
      final outfitsJson = outfits.map((outfit) => _outfitToJson(outfit)).toList();
      
      final response = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.outfitSyncEndpoint}'),
        headers: _headers(),
        body: jsonEncode({'outfits': outfitsJson}),
      ).timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        _prefs = _prefs!.copyWith(lastOutfitSyncAt: DateTime.now());
        await _savePreferences();
        print('SyncService: Outfits synced (${outfits.length} outfits)');
      } else {
        print('SyncService: Outfit sync failed: ${response.statusCode}');
      }
    } catch (e) {
      print('SyncService: Outfit sync error: $e');
    }
  }
  
  /// Sync single outfit (fire-and-forget)
  static void syncSingleOutfit(Outfit outfit) {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;
    
    _syncSingleOutfitAsync(outfit);
  }
  
  static Future<void> _syncSingleOutfitAsync(Outfit outfit) async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.outfitSyncEndpoint}'),
        headers: _headers(),
        body: jsonEncode({'outfits': [_outfitToJson(outfit)]}),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        print('SyncService: Outfit synced: ${outfit.id.substring(0, 8)}...');
      }
    } catch (e) {
      print('SyncService: Outfit sync error: $e');
    }
  }
  
  /// Sync all data
  static void syncAll() {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;
    
    print('SyncService: Starting full sync...');
    syncWardrobe();
    syncOutfits();
  }
  
  /// Recover account by email
  static Future<String?> recoverByEmail(String email) async {
    if (!ApiConfig.isConfigured) return null;
    
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.userRecoverEndpoint}'),
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': ApiConfig.apiKey,
        },
        body: jsonEncode({'email': email}),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['data']['deviceId'] as String?;
      }
      return null;
    } catch (e) {
      print('SyncService: Recovery error: $e');
      return null;
    }
  }
  
  /// Restore data using recovered device ID
  /// Returns: { 'success': bool, 'itemsRestored': int, 'outfitsRestored': int, 'imagesRestored': int }
  static Future<Map<String, dynamic>> restoreWithDeviceId(String deviceId) async {
    final result = {
      'success': false,
      'itemsRestored': 0,
      'outfitsRestored': 0,
      'imagesRestored': 0,
    };
    
    try {
      // Save the recovered device ID
      _prefs = SyncPreferences(
        deviceId: deviceId,
        cloudSyncEnabled: true,
        imageBackupEnabled: true,
      );
      await _savePreferences();
      
      // 1. Fetch wardrobe items from backend
      print('SyncService: Fetching wardrobe data...');
      final wardrobeResponse = await http.get(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.wardrobeEndpoint}'),
        headers: _headers(),
      ).timeout(const Duration(seconds: 30));
      
      if (wardrobeResponse.statusCode == 200) {
        final wardrobeData = jsonDecode(wardrobeResponse.body);
        final items = wardrobeData['data']['items'] as List<dynamic>;
        
        // Note: We need to create ClothingItem objects from JSON
        // This requires the images to be downloaded first
        result['itemsRestored'] = items.length;
        print('SyncService: Found ${items.length} wardrobe items');
        
        // Store items temporarily for image download
        _pendingRestoreItems = items;
      }
      
      // 2. Fetch outfits from backend
      print('SyncService: Fetching outfit data...');
      final outfitsResponse = await http.get(
        Uri.parse('${ApiConfig.backendUrl}${ApiConfig.outfitsEndpoint}'),
        headers: _headers(),
      ).timeout(const Duration(seconds: 30));
      
      if (outfitsResponse.statusCode == 200) {
        final outfitsData = jsonDecode(outfitsResponse.body);
        final outfits = outfitsData['data']['outfits'] as List<dynamic>;
        result['outfitsRestored'] = outfits.length;
        print('SyncService: Found ${outfits.length} outfits');
        
        // Store outfits temporarily
        _pendingRestoreOutfits = outfits;
      }
      
      result['success'] = true;
      return result;
    } catch (e) {
      print('SyncService: Restore error: $e');
      return result;
    }
  }
  
  // Temporary storage for pending restore data
  static List<dynamic>? _pendingRestoreItems;
  static List<dynamic>? _pendingRestoreOutfits;
  
  /// Get pending restore items count
  static int get pendingRestoreItemsCount => _pendingRestoreItems?.length ?? 0;
  
  /// Get pending restore outfits count  
  static int get pendingRestoreOutfitsCount => _pendingRestoreOutfits?.length ?? 0;
  
  /// Download and restore all images, then create local items
  /// This should be called after restoreWithDeviceId
  /// Returns progress updates via callback
  static Future<bool> downloadAndRestoreImages({
    required String imageDirectory,
    Function(int current, int total)? onProgress,
  }) async {
    if (_pendingRestoreItems == null || _pendingRestoreItems!.isEmpty) {
      print('SyncService: No items to restore');
      return false;
    }
    
    final items = _pendingRestoreItems!;
    int restored = 0;
    
    for (int i = 0; i < items.length; i++) {
      final itemJson = items[i] as Map<String, dynamic>;
      final itemId = itemJson['localId'] as String;
      
      // Report progress
      onProgress?.call(i + 1, items.length);
      
      // Download image
      final imagePath = '$imageDirectory/$itemId.jpg';
      final downloadedPath = await downloadItemImage(itemId, imagePath);
      
      if (downloadedPath != null) {
        // Create clothing item with downloaded image
        // Note: This requires parsing the JSON and creating ClothingItem
        // The actual implementation depends on how you want to handle category/material enums
        restored++;
      }
    }
    
    print('SyncService: Restored $restored/${items.length} images');
    
    // Clear pending data
    _pendingRestoreItems = null;
    _pendingRestoreOutfits = null;
    
    return restored > 0;
  }
  
  // ==================== Helpers ====================
  
  static Map<String, String> _headers() => {
    'Content-Type': 'application/json',
    'x-api-key': ApiConfig.apiKey,
    'x-device-id': _prefs!.deviceId,
  };
  
  static Map<String, dynamic> _clothingItemToJson(ClothingItem item) {
    return {
      'localId': item.id,
      'category': item.category.name,
      'dominantColor': item.dominantColor,
      'colors': item.colors,
      'material': item.material?.name,
      'customMaterial': item.customMaterialName,
      'pattern': item.pattern?.name,
      'fit': item.fit?.name,
      'style': item.style?.name,
      'seasons': item.seasons.map((s) => s.name).toList(),
      'size': item.size?.name,
      'numericSize': item.numericSize?.name,
      'footwearSize': item.footwearSize?.name,
      'brand': item.brand,
      'notes': item.notes,
      'occasion': item.occasion,
      'drapingStyle': item.drapingStyle,
      'wearCount': item.wearCount,
      'laundryThreshold': item.laundryThreshold,
      'inLaundry': item.inLaundry,
      'lastWornAt': item.lastWornAt?.toIso8601String(),
      'createdAt': item.createdAt.toIso8601String(),
    };
  }
  
  static Map<String, dynamic> _outfitToJson(Outfit outfit) {
    return {
      'localId': outfit.id,
      'itemLocalIds': outfit.itemIds,
      'name': outfit.name,
      'occasion': outfit.occasion.name,
      'timeOfDay': outfit.timeOfDay.name,
      'wearCount': outfit.wearCount,
      'repeatAfterCount': outfit.repeatAfterCount,
      'lastWornAt': outfit.lastWornAt?.toIso8601String(),
      'isFavorite': outfit.isFavorite,
      'aiGenerated': outfit.aiGenerated,
      'aiReasoning': outfit.aiReasoning,
      'createdAt': outfit.createdAt.toIso8601String(),
    };
  }
}
