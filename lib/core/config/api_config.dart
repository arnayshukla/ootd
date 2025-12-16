class ApiConfig {
  // Backend URL - Update this after Railway deployment
  static const String backendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'http://localhost:3000', // Local development
  );

  // OpenAI configuration (for direct calls - deprecated in production)
  static const String openaiApiKey = String.fromEnvironment(
    'OPENAI_API_KEY',
    defaultValue: '',
  );

  static const String openaiEndpoint =
      'https://api.openai.com/v1/chat/completions';
  static const String openaiModel = 'gpt-4o-mini';

  // Use backend proxy in production
  static bool get useBackendProxy =>
      backendUrl.contains('railway.app') || backendUrl.contains('production');

  static bool get isConfigured => useBackendProxy || openaiApiKey.isNotEmpty;
}
