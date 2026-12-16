import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import 'api_exception.dart';
import 'api_response.dart';

class ApiClient {
  ApiClient._internal();

  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  late final Dio _dio;

  Dio get dio => _dio;

  // Cached SharedPreferences instance + auth token in memory so we only hit
  // storage once at startup, instead of on every request (which is slow on
  // web where SharedPreferences is backed by SQLite).
  static SharedPreferences? _prefs;
  static String? _cachedToken;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    _cachedToken = _prefs!.getString('auth_token');

    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBase,
      connectTimeout: const Duration(seconds: AppConfig.connectTimeoutSeconds),
      receiveTimeout: const Duration(seconds: AppConfig.receiveTimeoutSeconds),
      sendTimeout: const Duration(seconds: AppConfig.receiveTimeoutSeconds),
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ));

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _cachedToken;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
      ),
    );
  }

  Future<void> saveToken(String token) async {
    _prefs ??= await SharedPreferences.getInstance();
    _cachedToken = token;
    await _prefs!.setString('auth_token', token);
  }

  String? getToken() => _cachedToken;

  Future<void> clearToken() async {
    _prefs ??= await SharedPreferences.getInstance();
    _cachedToken = null;
    await _prefs!.remove('auth_token');
  }

  Future<void> saveUser(Map<String, dynamic> user) async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setString('user', jsonEncode(user));
  }

  Future<Map<String, dynamic>?> getUser() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString('user');
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> clearUser() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.remove('user');
  }

  /// Executes a request and normalizes failures into [ApiException].
  Future<Response<T>> guard<T>(Future<Response<T>> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw ApiResponse.toException(e);
    }
  }
}
