import '../core/utils/app_logger.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/config/api_config.dart';
import '../core/constants/app_constants.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'auth_service.dart';
import 'database_service.dart';

/// Sync preferences stored in Hive
class SyncPreferences {
  final String deviceId;
  final String? email;
  final bool cloudSyncEnabled;
  final bool imageBackupEnabled;
  final bool backupPromptShown;
  final bool analyticsEnabled;
  final DateTime? lastSyncedAt;
  final DateTime? lastWardrobeSyncAt;
  final DateTime? lastOutfitSyncAt;

  final bool hasViewedWelcome;
  final String themeMode; // 'light' | 'dark' — default: 'light'

  SyncPreferences({
    required this.deviceId,
    this.email,
    this.cloudSyncEnabled = true,
    this.imageBackupEnabled = true,
    this.backupPromptShown = false,
    this.analyticsEnabled = true,
    this.lastSyncedAt,
    this.lastWardrobeSyncAt,
    this.lastOutfitSyncAt,
    this.hasViewedWelcome = false,
    this.themeMode = 'light',
  });

  Map<String, dynamic> toJson() => {
    'deviceId': deviceId,
    'email': email,
    'cloudSyncEnabled': cloudSyncEnabled,
    'imageBackupEnabled': imageBackupEnabled,
    'backupPromptShown': backupPromptShown,
    'analyticsEnabled': analyticsEnabled,
    'lastSyncedAt': lastSyncedAt?.toIso8601String(),
    'lastWardrobeSyncAt': lastWardrobeSyncAt?.toIso8601String(),
    'lastOutfitSyncAt': lastOutfitSyncAt?.toIso8601String(),
    'hasViewedWelcome': hasViewedWelcome,
    'themeMode': themeMode,
  };

  factory SyncPreferences.fromJson(Map<String, dynamic> json) =>
      SyncPreferences(
        deviceId: json['deviceId'] as String,
        email: json['email'] as String?,
        cloudSyncEnabled: json['cloudSyncEnabled'] as bool? ?? false,
        imageBackupEnabled: json['imageBackupEnabled'] as bool? ?? false,
        backupPromptShown: json['backupPromptShown'] as bool? ?? false,
        analyticsEnabled: json['analyticsEnabled'] as bool? ?? true,
        hasViewedWelcome: json['hasViewedWelcome'] as bool? ?? false,
        themeMode: json['themeMode'] as String? ?? 'light',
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
    bool? backupPromptShown,
    bool? analyticsEnabled,
    bool? hasViewedWelcome,
    String? themeMode,
    DateTime? lastSyncedAt,
    DateTime? lastWardrobeSyncAt,
    DateTime? lastOutfitSyncAt,
  }) => SyncPreferences(
    deviceId: deviceId,
    email: email ?? this.email,
    cloudSyncEnabled: cloudSyncEnabled ?? this.cloudSyncEnabled,
    imageBackupEnabled: imageBackupEnabled ?? this.imageBackupEnabled,
    backupPromptShown: backupPromptShown ?? this.backupPromptShown,
    analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
    hasViewedWelcome: hasViewedWelcome ?? this.hasViewedWelcome,
    themeMode: themeMode ?? this.themeMode,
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
    // Registration is NOT called here. It is the caller's responsibility:
    // - New users: triggered from ProfileSetupScreen after profile is saved
    // - Returning users: triggered from HomeScreen on startup
  }

  /// Load existing preferences or create new with UUID
  /// Load existing preferences or create new with UUID.
  static Future<void> _loadOrCreatePreferences() async {
    final stored = _syncBox.get(_syncPrefsKey);

    if (stored != null) {
      try {
        _prefs = SyncPreferences.fromJson(Map<String, dynamic>.from(stored));
        AppLogger.d(
          'SyncService: Loaded deviceId: ${_prefs!.deviceId.substring(0, 8)}...',
        );
      } catch (e) {
        AppLogger.e('SyncService: Error loading prefs, creating new: $e');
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
    AppLogger.d(
      'SyncService: Created new deviceId: ${deviceId.substring(0, 8)}...',
    );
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

  /// Mark the one-time backup consent prompt as shown
  static Future<void> markBackupPromptShown() async {
    _prefs = _prefs!.copyWith(backupPromptShown: true);
    await _savePreferences();
  }

  /// Mark that the user has seen and dismissed the welcome screen.
  /// After this, the app routes directly to HomeScreen on every launch.
  static Future<void> markWelcomeViewed() async {
    _prefs = _prefs!.copyWith(hasViewedWelcome: true);
    await _savePreferences();
  }

  /// Enable/disable anonymous analytics (PostHog). Persisted across launches.
  static Future<void> setAnalyticsEnabled(bool enabled) async {
    _prefs = _prefs!.copyWith(analyticsEnabled: enabled);
    await _savePreferences();
  }

  /// Persist the user's preferred theme mode ('light' | 'dark').
  static Future<void> setThemeMode(String mode) async {
    _prefs = _prefs!.copyWith(themeMode: mode);
    await _savePreferences();
  }

  /// Register the user with real profile data and then kick off a full sync.
  /// Call this once after the user completes onboarding (profile saved).
  static Future<void> registerAndSync() async {
    await _registerUser();
    syncAll();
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

  /// Register or update user on backend. Returns JWT on success.
  static Future<bool> _registerUser() async {
    if (!ApiConfig.isConfigured) {
      AppLogger.d('SyncService: API not configured, skipping registration');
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
          'appVersion': AppConstants.appVersion,
          'platform': Platform.isIOS ? 'ios' : 'android',
        },
      };

      final response = await http
          .post(
            Uri.parse(
              '${ApiConfig.backendUrl}${ApiConfig.userRegisterEndpoint}',
            ),
            headers: AuthService.registerHeaders(deviceId: _prefs!.deviceId),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final token = data['data']?['token'] as String?;
        if (token != null) {
          await AuthService.saveToken(token);
        }

        _prefs = _prefs!.copyWith(lastSyncedAt: DateTime.now());
        await _savePreferences();
        AppLogger.d('SyncService: User registered/updated successfully');
        return true;
      } else {
        AppLogger.w('SyncService: Registration failed: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      AppLogger.e('SyncService: Registration error: $e');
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

      final response = await http
          .post(
            Uri.parse(
              '${ApiConfig.backendUrl}${ApiConfig.wardrobeSyncEndpoint}',
            ),
            headers: await _headers(),
            body: jsonEncode({'items': itemsJson}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        _prefs = _prefs!.copyWith(lastWardrobeSyncAt: DateTime.now());
        await _savePreferences();
        AppLogger.d('SyncService: Wardrobe synced (${items.length} items)');
      } else {
        AppLogger.w(
          'SyncService: Wardrobe sync failed: ${response.statusCode}',
        );
      }
    } catch (e) {
      AppLogger.e('SyncService: Wardrobe sync error: $e');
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
      final response = await http
          .post(
            Uri.parse(
              '${ApiConfig.backendUrl}${ApiConfig.wardrobeSyncEndpoint}',
            ),
            headers: await _headers(),
            body: jsonEncode({
              'items': [_clothingItemToJson(item)],
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        AppLogger.d('SyncService: Item synced: ${item.id.substring(0, 8)}...');

        // Upload image if backup is enabled
        if (_prefs!.imageBackupEnabled && item.imagePath.isNotEmpty) {
          uploadItemImage(item.id, item.imagePath);
        }
      }
    } catch (e) {
      AppLogger.e('SyncService: Item sync error: $e');
    }
  }

  // ==================== Image Upload/Download ====================

  /// Upload item image to R2 (fire-and-forget)
  static void uploadItemImage(String itemId, String localImagePath) {
    if (!_prefs!.imageBackupEnabled || !ApiConfig.isConfigured) return;

    _uploadItemImageAsync(itemId, localImagePath);
  }

  static Future<bool> _uploadItemImageAsync(
    String itemId,
    String localImagePath,
  ) async {
    try {
      // 1. Get signed upload URL from backend
      final urlResponse = await http
          .post(
            Uri.parse(
              '${ApiConfig.backendUrl}${ApiConfig.storageUploadUrlEndpoint}',
            ),
            headers: await _headers(),
            body: jsonEncode({'itemId': itemId, 'contentType': 'image/jpeg'}),
          )
          .timeout(const Duration(seconds: 10));

      if (urlResponse.statusCode != 200) {
        AppLogger.w(
          'SyncService: Failed to get upload URL: ${urlResponse.statusCode}',
        );
        return false;
      }

      final urlData = jsonDecode(urlResponse.body);
      final uploadUrl = urlData['data']['uploadUrl'] as String;

      // 2. Read image file
      final imageFile = File(localImagePath);
      if (!await imageFile.exists()) {
        AppLogger.w('SyncService: Image file not found: $localImagePath');
        return false;
      }

      final imageBytes = await imageFile.readAsBytes();

      // 3. Upload to R2 using signed URL
      final uploadResponse = await http
          .put(
            Uri.parse(uploadUrl),
            headers: {'Content-Type': 'image/jpeg'},
            body: imageBytes,
          )
          .timeout(const Duration(seconds: 60));

      if (uploadResponse.statusCode == 200) {
        AppLogger.d(
          'SyncService: Image uploaded: ${itemId.substring(0, 8)}...',
        );
        return true;
      } else {
        AppLogger.w(
          'SyncService: Image upload failed: ${uploadResponse.statusCode}',
        );
        return false;
      }
    } catch (e) {
      AppLogger.e('SyncService: Image upload error: $e');
      return false;
    }
  }

  /// Download item image from R2
  static Future<String?> downloadItemImage(
    String itemId,
    String savePath,
  ) async {
    if (!ApiConfig.isConfigured) return null;

    try {
      // 1. Get signed download URL from backend
      final urlResponse = await http
          .post(
            Uri.parse(
              '${ApiConfig.backendUrl}${ApiConfig.storageDownloadUrlEndpoint}',
            ),
            headers: await _headers(),
            body: jsonEncode({'itemId': itemId}),
          )
          .timeout(const Duration(seconds: 10));

      if (urlResponse.statusCode != 200) {
        AppLogger.w(
          'SyncService: Failed to get download URL: ${urlResponse.statusCode}',
        );
        return null;
      }

      final urlData = jsonDecode(urlResponse.body);
      final downloadUrl = urlData['data']['downloadUrl'] as String;

      // 2. Download image
      final downloadResponse = await http
          .get(Uri.parse(downloadUrl))
          .timeout(const Duration(seconds: 60));

      if (downloadResponse.statusCode != 200) {
        AppLogger.w(
          'SyncService: Image download failed: ${downloadResponse.statusCode}',
        );
        return null;
      }

      // 3. Save to local file
      final file = File(savePath);
      await file.writeAsBytes(downloadResponse.bodyBytes);

      AppLogger.d(
        'SyncService: Image downloaded: ${itemId.substring(0, 8)}...',
      );
      return savePath;
    } catch (e) {
      AppLogger.e('SyncService: Image download error: $e');
      return null;
    }
  }

  /// Upload all wardrobe images (for initial backup)
  static Future<void> uploadAllImages() async {
    if (!_prefs!.imageBackupEnabled || !ApiConfig.isConfigured) return;

    final items = DatabaseService.getAllClothingItems();
    AppLogger.d('SyncService: Starting upload of ${items.length} images...');

    int uploaded = 0;
    for (final item in items) {
      if (item.imagePath.isNotEmpty) {
        final success = await _uploadItemImageAsync(item.id, item.imagePath);
        if (success) uploaded++;
      }
    }

    AppLogger.d('SyncService: Uploaded $uploaded/${items.length} images');
  }

  /// Mark item as deleted (fire-and-forget)
  static void markItemDeleted(String itemId) {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;

    _markItemDeletedAsync(itemId);
  }

  static Future<void> _markItemDeletedAsync(String itemId) async {
    try {
      final response = await http
          .post(
            Uri.parse(
              '${ApiConfig.backendUrl}${ApiConfig.wardrobeSyncEndpoint}',
            ),
            headers: await _headers(),
            body: jsonEncode({
              'items': [
                {'localId': itemId, 'isDeleted': true},
              ],
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        AppLogger.d(
          'SyncService: Item marked deleted: ${itemId.substring(0, 8)}...',
        );
      }
    } catch (e) {
      AppLogger.e('SyncService: Delete sync error: $e');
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

      final outfitsJson = outfits
          .map((outfit) => _outfitToJson(outfit))
          .toList();

      final response = await http
          .post(
            Uri.parse('${ApiConfig.backendUrl}${ApiConfig.outfitSyncEndpoint}'),
            headers: await _headers(),
            body: jsonEncode({'outfits': outfitsJson}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        _prefs = _prefs!.copyWith(lastOutfitSyncAt: DateTime.now());
        await _savePreferences();
        AppLogger.d('SyncService: Outfits synced (${outfits.length} outfits)');
      } else {
        AppLogger.w('SyncService: Outfit sync failed: ${response.statusCode}');
      }
    } catch (e) {
      AppLogger.e('SyncService: Outfit sync error: $e');
    }
  }

  /// Sync single outfit (fire-and-forget)
  static void syncSingleOutfit(Outfit outfit) {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;

    _syncSingleOutfitAsync(outfit);
  }

  static Future<void> _syncSingleOutfitAsync(Outfit outfit) async {
    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.backendUrl}${ApiConfig.outfitSyncEndpoint}'),
            headers: await _headers(),
            body: jsonEncode({
              'outfits': [_outfitToJson(outfit)],
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        AppLogger.d(
          'SyncService: Outfit synced: ${outfit.id.substring(0, 8)}...',
        );
      }
    } catch (e) {
      AppLogger.e('SyncService: Outfit sync error: $e');
    }
  }

  /// Sync all data
  static void syncAll() {
    if (!_prefs!.cloudSyncEnabled || !ApiConfig.isConfigured) return;

    AppLogger.d('SyncService: Starting full sync...');
    syncWardrobe();
    syncOutfits();
  }

  /// Send OTP for email verification or recovery. Returns null on success, or an error message on failure.
  static Future<String?> sendOtp(
    String email, {
    required String purpose,
  }) async {
    if (!ApiConfig.isConfigured) return 'Cloud sync is not configured.';

    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.backendUrl}${ApiConfig.otpSendEndpoint}'),
            headers: AuthService.registerHeaders(deviceId: _prefs!.deviceId),
            body: jsonEncode({'email': email, 'purpose': purpose}),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return null; // Success
      } else {
        try {
          final data = jsonDecode(response.body);
          return data['error'] ?? 'Failed to send code. Please try again.';
        } catch (_) {
          return 'Error ${response.statusCode}: Failed to send code.';
        }
      }
    } catch (e) {
      AppLogger.e('SyncService: Send OTP error: $e');
      return 'Network error or server unreachable.';
    }
  }

  /// Verify OTP code
  static Future<Map<String, dynamic>?> verifyOtp(
    String email,
    String otp, {
    required String purpose,
  }) async {
    if (!ApiConfig.isConfigured) return null;

    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.backendUrl}${ApiConfig.otpVerifyEndpoint}'),
            headers: AuthService.registerHeaders(deviceId: _prefs!.deviceId),
            body: jsonEncode({'email': email, 'otp': otp, 'purpose': purpose}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }

      final errorData = jsonDecode(response.body);
      return {'success': false, ...errorData};
    } catch (e) {
      AppLogger.e('SyncService: Verify OTP error: $e');
      return null;
    }
  }

  /// Recover account by email (requires prior OTP verification)
  static Future<String?> recoverByEmail(String email) async {
    if (!ApiConfig.isConfigured) return null;

    try {
      final response = await http
          .post(
            Uri.parse(
              '${ApiConfig.backendUrl}${ApiConfig.userRecoverEndpoint}',
            ),
            headers: AuthService.registerHeaders(deviceId: _prefs!.deviceId),
            body: jsonEncode({'email': email}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['data']?['token'] as String?;
        if (token != null) {
          await AuthService.saveToken(token);
        }
        return data['data']['deviceId'] as String?;
      }
      return null;
    } catch (e) {
      AppLogger.e('SyncService: Recovery error: $e');
      return null;
    }
  }

  /// Restore data using recovered device ID
  /// This fetches data from backend and restores it locally
  static Future<Map<String, dynamic>> restoreWithDeviceId(
    String deviceId, {
    required String imageDirectory,
    Function(String status, int current, int total)? onProgress,
  }) async {
    final result = {
      'success': false,
      'itemsRestored': 0,
      'outfitsRestored': 0,
      'imagesDownloaded': 0,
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
      onProgress?.call('Fetching wardrobe...', 0, 0);
      AppLogger.d('SyncService: Fetching wardrobe data...');

      final wardrobeResponse = await http
          .get(
            Uri.parse('${ApiConfig.backendUrl}${ApiConfig.wardrobeEndpoint}'),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 30));

      List<dynamic> items = [];
      if (wardrobeResponse.statusCode == 200) {
        final wardrobeData = jsonDecode(wardrobeResponse.body);
        items = wardrobeData['data']['items'] as List<dynamic>;
        AppLogger.d('SyncService: Found ${items.length} wardrobe items');
      }

      // 2. Fetch outfits from backend
      onProgress?.call('Fetching outfits...', 0, 0);
      AppLogger.d('SyncService: Fetching outfit data...');

      final outfitsResponse = await http
          .get(
            Uri.parse('${ApiConfig.backendUrl}${ApiConfig.outfitsEndpoint}'),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 30));

      List<dynamic> outfits = [];
      if (outfitsResponse.statusCode == 200) {
        final outfitsData = jsonDecode(outfitsResponse.body);
        outfits = outfitsData['data']['outfits'] as List<dynamic>;
        AppLogger.d('SyncService: Found ${outfits.length} outfits');
      }

      // 3. Ensure image directory exists
      final imageDir = Directory(imageDirectory);
      if (!await imageDir.exists()) {
        await imageDir.create(recursive: true);
      }

      // 4. Download images and create local items
      for (int i = 0; i < items.length; i++) {
        final itemJson = items[i] as Map<String, dynamic>;
        final itemId = itemJson['localId'] as String;

        onProgress?.call('Downloading images...', i + 1, items.length);

        // Download image
        final imagePath = '$imageDirectory/$itemId.jpg';
        final downloadedPath = await downloadItemImage(itemId, imagePath);

        if (downloadedPath != null) {
          result['imagesDownloaded'] = (result['imagesDownloaded'] as int) + 1;

          // Create ClothingItem from JSON and save locally
          final clothingItem = _jsonToClothingItem(itemJson, downloadedPath);
          if (clothingItem != null) {
            await DatabaseService.saveClothingItem(
              clothingItem,
              skipSync: true,
            );
            result['itemsRestored'] = (result['itemsRestored'] as int) + 1;
            AppLogger.d('SyncService: Restored item $itemId with image');
          }
        } else {
          // Create item without image if download failed (image might not have been backed up)
          AppLogger.w(
            'SyncService: Image download failed for $itemId, creating item without image',
          );
          final clothingItem = _jsonToClothingItem(itemJson, '');
          if (clothingItem != null) {
            await DatabaseService.saveClothingItem(
              clothingItem,
              skipSync: true,
            );
            result['itemsRestored'] = (result['itemsRestored'] as int) + 1;
            AppLogger.d('SyncService: Restored item $itemId without image');
          }
        }
      }

      // 5. Restore outfits
      onProgress?.call('Restoring outfits...', 0, outfits.length);
      for (final outfitJson in outfits) {
        final outfit = _jsonToOutfit(outfitJson as Map<String, dynamic>);
        if (outfit != null) {
          await DatabaseService.saveOutfit(outfit, skipSync: true);
          result['outfitsRestored'] = (result['outfitsRestored'] as int) + 1;
        }
      }

      result['success'] = true;
      AppLogger.d(
        'SyncService: Restore complete - ${result['itemsRestored']} items, ${result['outfitsRestored']} outfits',
      );
      return result;
    } catch (e) {
      AppLogger.e('SyncService: Restore error: $e');
      return result;
    }
  }

  /// Convert JSON from backend to ClothingItem
  static ClothingItem? _jsonToClothingItem(
    Map<String, dynamic> json,
    String imagePath,
  ) {
    try {
      // Parse category (string name to enum index)
      final categoryName = json['category'] as String?;
      int categoryIndex = 0;
      if (categoryName != null) {
        final idx = ClothingCategory.values.indexWhere(
          (c) => c.name.toLowerCase() == categoryName.toLowerCase(),
        );
        if (idx >= 0) categoryIndex = idx;
      }

      // Parse material
      int? materialIndex;
      final materialName = json['material'] as String?;
      if (materialName != null) {
        final idx = ClothingMaterial.values.indexWhere(
          (m) => m.name.toLowerCase() == materialName.toLowerCase(),
        );
        if (idx >= 0) materialIndex = idx;
      }

      // Parse fit
      int? fitIndex;
      final fitName = json['fit'] as String?;
      if (fitName != null) {
        final idx = FitType.values.indexWhere(
          (f) => f.name.toLowerCase() == fitName.toLowerCase(),
        );
        if (idx >= 0) fitIndex = idx;
      }

      // Parse style
      int? styleIndex;
      final styleName = json['style'] as String?;
      if (styleName != null) {
        final idx = StyleType.values.indexWhere(
          (s) => s.name.toLowerCase() == styleName.toLowerCase(),
        );
        if (idx >= 0) styleIndex = idx;
      }

      // Parse pattern
      int? patternIndex;
      final patternName = json['pattern'] as String?;
      if (patternName != null) {
        final idx = Pattern.values.indexWhere(
          (p) => p.name.toLowerCase() == patternName.toLowerCase(),
        );
        if (idx >= 0) patternIndex = idx;
      }

      // Parse seasons
      List<int>? seasonIndices;
      final seasons = json['seasons'] as List<dynamic>?;
      if (seasons != null && seasons.isNotEmpty) {
        seasonIndices = seasons.map((s) {
          final idx = Season.values.indexWhere(
            (season) => season.name.toLowerCase() == s.toString().toLowerCase(),
          );
          return idx >= 0 ? idx : 0;
        }).toList();
      }

      return ClothingItem(
        id: json['localId'] as String,
        imagePath: imagePath,
        categoryIndex: categoryIndex,
        dominantColor: json['dominantColor'] as String?,
        colors: (json['colors'] as List<dynamic>?)?.cast<String>(),
        materialIndex: materialIndex,
        fitIndex: fitIndex,
        styleIndex: styleIndex,
        brand: json['brand'] as String?,
        notes: json['notes'] as String?,
        wearCount: json['wearCount'] as int? ?? 0,
        laundryThreshold: json['laundryThreshold'] as int? ?? 5,
        inLaundry: json['inLaundry'] as bool? ?? false,
        isFavorite: json['isFavorite'] as bool? ?? false,
        customMaterialName: json['customMaterial'] as String?,
        occasion: json['occasion'] as String?,
        drapingStyle: json['drapingStyle'] as String?,
        patternIndex: patternIndex,
        seasonIndices: seasonIndices,
      );
    } catch (e) {
      AppLogger.e('SyncService: Error parsing clothing item: $e');
      return null;
    }
  }

  /// Convert JSON from backend to Outfit
  static Outfit? _jsonToOutfit(Map<String, dynamic> json) {
    try {
      // Parse occasion
      final occasionName = json['occasion'] as String?;
      int occasionIndex = 0;
      if (occasionName != null) {
        final idx = OccasionType.values.indexWhere(
          (o) => o.name.toLowerCase() == occasionName.toLowerCase(),
        );
        if (idx >= 0) occasionIndex = idx;
      }

      // Parse time of day
      final timeOfDayName = json['timeOfDay'] as String?;
      int timeOfDayIndex = 0;
      if (timeOfDayName != null) {
        final idx = TimeOfDayType.values.indexWhere(
          (t) => t.name.toLowerCase() == timeOfDayName.toLowerCase(),
        );
        if (idx >= 0) timeOfDayIndex = idx;
      }

      return Outfit(
        id: json['localId'] as String,
        itemIds: (json['itemLocalIds'] as List<dynamic>).cast<String>(),
        occasionIndex: occasionIndex,
        timeOfDayIndex: timeOfDayIndex,
        name: json['name'] as String?,
        wearCount: json['wearCount'] as int? ?? 0,
        repeatAfterCount: json['repeatAfterCount'] as int? ?? 3,
        isFavorite: json['isFavorite'] as bool? ?? false,
        aiGenerated: json['aiGenerated'] as bool?,
        aiReasoning: json['aiReasoning'] as String?,
        creationMode: json['creationMode'] as String?,
        anchorItemId: json['anchorItemLocalId'] as String?,
        aiInteractionCount: json['aiInteractionCount'] as int?,
        acceptedSuggestionCount: json['acceptedSuggestionCount'] as int?,
      );
    } catch (e) {
      AppLogger.e('SyncService: Error parsing outfit: $e');
      return null;
    }
  }

  // ==================== Helpers ====================

  static Future<Map<String, String>> _headers() async {
    return await AuthService.authHeaders(deviceId: _prefs!.deviceId);
  }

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
      'isFavorite': item.isFavorite,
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
      'creationMode': outfit.creationMode,
      'anchorItemLocalId': outfit.anchorItemId,
      'aiInteractionCount': outfit.aiInteractionCount,
      'acceptedSuggestionCount': outfit.acceptedSuggestionCount,
      'createdAt': outfit.createdAt.toIso8601String(),
    };
  }
}
