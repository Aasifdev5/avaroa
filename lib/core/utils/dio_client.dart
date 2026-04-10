// lib/core/utils/dio_client.dart
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';
import 'secure_storage.dart';

class DioClient {
  static String? _token;
  static bool _isInitialized = false;

  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      // CRITICAL FIX: Don't throw on 4xx errors, let us handle them
      validateStatus: (status) => status != null && status < 500,
    ),
  )..interceptors.addAll([
      LogInterceptor(
        request: kDebugMode,
        requestHeader: kDebugMode,
        responseBody: kDebugMode,
        error: kDebugMode,
        logPrint: (object) => debugPrint('🌐 DIO: $object'),
      ),
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // CRITICAL FIX: Always ensure token is loaded
          final token = await _getToken();

          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
            if (kDebugMode) {
              debugPrint(
                  '🔑 Token attached: ${token.substring(0, token.length > 15 ? 15 : token.length)}...');
            }
          } else {
            debugPrint('⚠️ No token for request to ${options.path}');
          }

          // CRITICAL FIX: Log full URL for debugging
          debugPrint(
              '📡 Request: ${options.method} ${options.baseUrl}${options.path}');

          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          // CRITICAL FIX: Detailed error logging
          debugPrint('❌ DIO ERROR:');
          debugPrint('   URL: ${e.requestOptions.uri}');
          debugPrint('   Type: ${e.type}');
          debugPrint('   Message: ${e.message}');

          if (e.error != null) {
            debugPrint('   Error: ${e.error}');
          }

          if (e.response != null) {
            debugPrint('   Status: ${e.response?.statusCode}');
            debugPrint('   Data: ${e.response?.data}');
          }

          if (e.response?.statusCode == 401) {
            debugPrint('🚫 Token expired, clearing...');
            await clearAuthToken();
          }

          return handler.next(e);
        },
        onResponse: (response, handler) {
          debugPrint(
              '✅ Response: ${response.statusCode} for ${response.requestOptions.path}');
          return handler.next(response);
        },
      ),
    ]);

  static Dio get instance {
    if (!_isInitialized) {
      debugPrint(
          '⚠️ Warning: DioClient not initialized, token may not be loaded');
    }
    return _dio;
  }

  // ================= TOKEN MANAGEMENT =================

  static Future<void> initialize() async {
    try {
      _token = await SecureStorage.read('auth_token');
      _isInitialized = true;
      debugPrint('🔐 DioClient initialized. Token exists: ${_token != null}');
      if (_token != null) {
        debugPrint(
            '   Token preview: ${_token!.substring(0, _token!.length > 20 ? 20 : _token!.length)}...');
      }
    } catch (e) {
      debugPrint('❌ Error initializing DioClient: $e');
      _isInitialized = true; // Still mark as initialized to prevent loops
      rethrow;
    }
  }

  static Future<void> setAuthToken(String token) async {
    _token = token;
    await SecureStorage.write('auth_token', token);
    debugPrint('💾 Token saved successfully');
  }

  static Future<String?> _getToken() async {
    // CRITICAL FIX: Always check memory first, then storage
    if (_token != null) return _token;
    _token = await SecureStorage.read('auth_token');
    return _token;
  }

  static Future<void> clearAuthToken() async {
    _token = null;
    await SecureStorage.delete('auth_token');
    debugPrint('🗑️ Token cleared from storage');
  }

  static Future<bool> isAuthenticated() async {
    final token = await _getToken();
    final isAuth = token != null && token.isNotEmpty;
    debugPrint('🔐 Auth check: $isAuth');
    return isAuth;
  }

  static String? get currentToken => _token;
}
