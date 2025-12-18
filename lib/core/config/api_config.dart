class ApiConfig {
  // Backend URL - Railway production deployment
  static const String backendUrl =
      'https://ootd-production-0dd9.up.railway.app';

  // OpenAI configuration (deprecated - using backend proxy)
  static const String openaiApiKey = '';
  static const String openaiEndpoint =
      'https://api.openai.com/v1/chat/completions';
  static const String openaiModel = 'gpt-4o-mini';

  // Always use backend proxy in production
  static bool get useBackendProxy => true;

  static bool get isConfigured => backendUrl.isNotEmpty;
}
