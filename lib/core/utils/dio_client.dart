// lib/core/utils/dio_client.dart
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';
import '../utils/secure_storage.dart';

class DioClient {
  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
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
          // Add auth token if available
          final token = await _getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          // Handle 401 - Token expired
          if (e.response?.statusCode == 401) {
            await clearAuthToken();
            // You might want to notify the app to redirect to login
          }
          return handler.next(e);
        },
      ),
    ]);

  static Dio get instance => _dio;

  static Future<void> setAuthToken(String token) async {
    await SecureStorage.write('auth_token', token);
  }

  static Future<String?> _getToken() async {
    return await SecureStorage.read('auth_token');
  }

  static Future<void> clearAuthToken() async {
    await SecureStorage.delete('auth_token');
  }

  // Optional: Check if user is logged in
  static Future<bool> isAuthenticated() async {
    final token = await _getToken();
    return token != null && token.isNotEmpty;
  }
}
