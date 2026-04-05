import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart'; // ✅ required for debugPrint
import 'package:dio/dio.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import '../core/constants/api_constants.dart';

class ApiService {
  static final Dio _dio = Dio(BaseOptions(
    baseUrl: ApiConstants.baseUrl,
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 30),

    // ✅ Redirect handling
    followRedirects: true,
    maxRedirects: 5,
    validateStatus: (status) => status != null && status < 500,

    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    },
  ));

  static String? _token;

  // ✅ Initialize interceptors (CALL THIS ON APP START)
  static void initialize() {
    _dio.interceptors.clear();

    _dio.interceptors.add(LogInterceptor(
      request: true,
      requestHeader: true,
      requestBody: true,
      responseHeader: true,
      responseBody: true,
      error: true,
      logPrint: (object) => debugPrint('🌐 API: $object'),
    ));
  }

  static void setToken(String token) {
    _token = token;
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  static void clearToken() {
    _token = null;
    _dio.options.headers.remove('Authorization');
  }

  static String? get token => _token;

  // =======================
  // BASIC METHODS
  // =======================

  static Future<dynamic> get(String endpoint) async {
    try {
      final response = await _dio.get(endpoint);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  static Future<dynamic> post(
      String endpoint, Map<String, dynamic> data) async {
    try {
      final response = await _dio.post(endpoint, data: data);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  static Future<dynamic> put(String endpoint, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put(endpoint, data: data);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  static Future<dynamic> delete(String endpoint) async {
    try {
      final response = await _dio.delete(endpoint);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // =======================
  // FILE UPLOADS
  // =======================

  static Future<dynamic> uploadFile(
    String endpoint, {
    required String filePath,
    required String fieldName,
    Map<String, dynamic>? fields,
  }) async {
    try {
      final mimeType = lookupMimeType(filePath) ?? 'application/octet-stream';
      final mimeSplit = mimeType.split('/');

      final formData = FormData.fromMap({
        fieldName: await MultipartFile.fromFile(
          filePath,
          contentType: MediaType(mimeSplit[0], mimeSplit[1]),
        ),
        if (fields != null) ...fields,
      });

      final response = await _dio.post(
        endpoint,
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );

      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  static Future<dynamic> uploadPod(
    String endpoint, {
    required List<String> photoPaths,
    required String signaturePath,
    required String receiverName,
    String? notes,
    double? lat,
    double? lng,
  }) async {
    try {
      final Map<String, dynamic> formMap = {
        'receiver_name': receiverName,
        if (notes != null) 'notes': notes,
        if (lat != null) 'location[lat]': lat.toString(),
        if (lng != null) 'location[lng]': lng.toString(),
      };

      // Photos
      for (int i = 0; i < photoPaths.length; i++) {
        final path = photoPaths[i];
        final mimeType = lookupMimeType(path) ?? 'image/jpeg';
        final mimeSplit = mimeType.split('/');

        formMap['photos[$i]'] = await MultipartFile.fromFile(
          path,
          contentType: MediaType(mimeSplit[0], mimeSplit[1]),
        );
      }

      // Signature
      final sigMime = lookupMimeType(signaturePath) ?? 'image/png';
      final sigSplit = sigMime.split('/');

      formMap['signature'] = await MultipartFile.fromFile(
        signaturePath,
        contentType: MediaType(sigSplit[0], sigSplit[1]),
      );

      final response = await _dio.post(
        endpoint,
        data: FormData.fromMap(formMap),
        options: Options(contentType: 'multipart/form-data'),
      );

      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  static Future<dynamic> uploadMultipleFiles(
    String endpoint, {
    required Map<String, dynamic> fields,
  }) async {
    try {
      final response = await _dio.post(
        endpoint,
        data: FormData.fromMap(fields),
        options: Options(contentType: 'multipart/form-data'),
      );

      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // =======================
  // ERROR HANDLING (ENHANCED)
  // =======================

  static String _handleError(DioException e) {
    if (e.response != null) {
      final statusCode = e.response?.statusCode;
      final data = e.response?.data;

      // Redirect issues
      if (statusCode == 301 || statusCode == 302) {
        return 'Redirect error. Check API URL (http vs https).';
      }

      if (statusCode == 400) {
        if (data is Map && data['errors'] != null) {
          final errors = data['errors'] as Map;
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) {
            return first.first.toString();
          }
          return errors.toString();
        }
        return data?['message'] ?? 'Bad request (400)';
      }

      if (statusCode == 401) return 'Unauthorized (401)';
      if (statusCode == 404) return 'Endpoint not found (404)';

      if (statusCode == 422) {
        if (data is Map && data['errors'] != null) {
          final errors = data['errors'] as Map;
          return errors.values.first.toString();
        }
        return data?['message'] ?? 'Validation error (422)';
      }

      if (statusCode == 500) return 'Server error (500)';

      return 'HTTP $statusCode: ${data?['message'] ?? e.message}';
    }

    // Network errors
    if (e.type == DioExceptionType.connectionTimeout) {
      return 'Connection timeout';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'No internet connection';
    }
    if (e.type == DioExceptionType.badResponse) {
      return 'Invalid server response';
    }

    return e.message ?? 'Unknown error';
  }
}
