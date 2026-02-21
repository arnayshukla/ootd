class ApiConfig {
  static const String backendUrl =
      'https://ootd-production-0dd9.up.railway.app';

  // PostHog project API key — write-only, safe to commit.
  // Replace YOUR_POSTHOG_KEY with your actual key from app.posthog.com
  static const String posthogKey =
      'phc_FpVwfF3pVh0iDSjE4R9hUTzNEJQs3K48kLggtNo9VyM';
  static const String posthogHost = 'https://us.i.posthog.com';

  // API key used ONLY for the /register bootstrap endpoint.
  // All subsequent requests use JWT Bearer tokens via AuthService.
  static const String apiKey =
      '30cfae3f1725d52984bbecdc4e8040dd1020a86f863ea076026f266f4a356e73';

  // Auth endpoints (public -- API key only)
  static const String userRegisterEndpoint = '/api/user/register';
  static const String userRecoverEndpoint = '/api/user/recover';
  static const String refreshTokenEndpoint = '/api/user/refresh-token';

  // OTP endpoints (public -- API key only)
  static const String otpSendEndpoint = '/api/otp/send';
  static const String otpVerifyEndpoint = '/api/otp/verify';

  // User endpoints (JWT protected)
  static String userEndpoint(String deviceId) => '/api/user/$deviceId';

  // Wardrobe endpoints (JWT protected)
  static const String wardrobeSyncEndpoint = '/api/wardrobe/sync';
  static const String wardrobeEndpoint = '/api/wardrobe';
  static const String wardrobeItemEndpoint = '/api/wardrobe/item';
  static const String wardrobeCategoriesEndpoint = '/api/wardrobe/categories';

  // Outfit endpoints (JWT protected)
  static const String outfitSyncEndpoint = '/api/outfits/sync';
  static const String outfitsEndpoint = '/api/outfits';
  static const String outfitGenerateEndpoint = '/api/outfits/generate';

  // Storage endpoints (JWT protected)
  static const String storageStatusEndpoint = '/api/storage/status';
  static const String storageUploadUrlEndpoint = '/api/storage/upload-url';
  static const String storageDownloadUrlEndpoint = '/api/storage/download-url';
  static const String storageDownloadUrlsEndpoint =
      '/api/storage/download-urls';
  static const String storageListEndpoint = '/api/storage/list';

  static bool get useBackendProxy => true;

  static bool get isConfigured =>
      backendUrl.isNotEmpty &&
      apiKey.isNotEmpty &&
      apiKey != 'YOUR_API_KEY_HERE';

  static bool get isSyncEnabled => isConfigured;
}
