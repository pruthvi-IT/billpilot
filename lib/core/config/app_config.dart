class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.environment,
    this.connectTimeout = const Duration(seconds: 45),
    this.receiveTimeout = const Duration(seconds: 60),
    this.sendTimeout = const Duration(seconds: 30),
  });

  factory AppConfig.fromEnvironment() {
    const baseUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:8000/api/v1',
    );
    const appEnv = String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'development',
    );
    return const AppConfig(apiBaseUrl: baseUrl, environment: appEnv);
  }

  final String apiBaseUrl;
  final String environment;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;

  bool get isDevelopment => environment.toLowerCase() == 'development';
}
