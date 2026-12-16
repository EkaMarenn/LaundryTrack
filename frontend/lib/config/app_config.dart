import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Base URL of the Laravel API (api/v1 prefix is added by the client).
/// Use `flutter run --dart-define=API_BASE_URL=http://...` to override.
class AppConfig {
  static String get baseUrl {
    const configured = String.fromEnvironment('API_BASE_URL');
    if (configured.isNotEmpty) return configured;

    // Android emulator cannot reach the host as 127.0.0.1; other platforms
    // (desktop/web) run the API on the same host.
    // Untuk perangkat fisik: jalankan dengan
    //   flutter run --dart-define=API_BASE_URL=http://IP_LAN_KOMPUTER:8000
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return 'http://127.0.0.1:8000';
    }
    return 'http://10.0.2.2:8000';
  }

  static String get apiBase => '$baseUrl/api/v1';

  // Kept consistent with backend
  static const String appName = 'Umbahno';
  static const int connectTimeoutSeconds = 10;
  static const int receiveTimeoutSeconds = 20;
}
