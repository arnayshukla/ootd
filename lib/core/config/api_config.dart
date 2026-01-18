class ApiConfig {
  // Backend URL - Railway production deployment
  static const String backendUrl =
      'https://ootd-production-0dd9.up.railway.app';

  // API Key for backend authentication
  // TODO: Move to secure storage or environment variable for production
  static const String apiKey = '30cfae3f1725d52984bbecdc4e8040dd1020a86f863ea076026f266f4a356e73';

  // API Endpoints
  static const String userRegisterEndpoint = '/api/user/register';
  static const String userRecoverEndpoint = '/api/user/recover';
  static String userEndpoint(String deviceId) => '/api/user/$deviceId';
  
  static const String wardrobeSyncEndpoint = '/api/wardrobe/sync';
  static const String wardrobeEndpoint = '/api/wardrobe';
  static const String wardrobeItemEndpoint = '/api/wardrobe/item';
  static const String wardrobeCategoriesEndpoint = '/api/wardrobe/categories';
  
  static const String outfitSyncEndpoint = '/api/outfits/sync';
  static const String outfitsEndpoint = '/api/outfits';
  static const String outfitGenerateEndpoint = '/api/outfits/generate';
  
  // Storage endpoints (R2)
  static const String storageStatusEndpoint = '/api/storage/status';
  static const String storageUploadUrlEndpoint = '/api/storage/upload-url';
  static const String storageDownloadUrlEndpoint = '/api/storage/download-url';
  static const String storageDownloadUrlsEndpoint = '/api/storage/download-urls';
  static const String storageListEndpoint = '/api/storage/list';
  
  // Legacy endpoint (for backward compatibility)
  static const String legacyGenerateOutfitEndpoint = '/api/generate-outfit';

  // OpenAI configuration (deprecated - using backend proxy)
  static const String openaiApiKey = '';
  static const String openaiEndpoint =
      'https://api.openai.com/v1/chat/completions';
  static const String openaiModel = 'gpt-4o-mini';

  // Always use backend proxy in production
  static bool get useBackendProxy => true;

  static bool get isConfigured => backendUrl.isNotEmpty && apiKey.isNotEmpty && apiKey != 'YOUR_API_KEY_HERE';
  
  static bool get isSyncEnabled => isConfigured;
}
