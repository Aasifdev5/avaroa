// lib/services/api_service.dart (Updated with query parameters support)
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import '../core/constants/api_constants.dart';
import '../core/utils/secure_storage.dart';

class ApiService {
  static Dio? _dio;

  static Dio get dio {
    _dio ??= _createDio();
    return _dio!;
  }

  static Dio _createDio() {
    final dio = Dio(BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      followRedirects: true,
      maxRedirects: 5,
      validateStatus: (status) => status != null && status < 500,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ));

    // Add interceptors
    dio.interceptors.add(LogInterceptor(
      request: true,
      requestHeader: true,
      requestBody: true,
      responseHeader: true,
      responseBody: true,
      error: true,
      logPrint: (object) => debugPrint('🌐 API: $object'),
    ));

    // Add auth interceptor
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await SecureStorage.read('auth_token');
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onError: (DioException e, handler) async {
        if (e.response?.statusCode == 401) {
          await SecureStorage.delete('auth_token');
        }
        return handler.next(e);
      },
    ));

    return dio;
  }

  static Future<void> initialize() async {
    _dio = _createDio();
    final token = await SecureStorage.read('auth_token');
    if (token != null && token.isNotEmpty) {
      _dio?.options.headers['Authorization'] = 'Bearer $token';
    }
  }

  static Future<void> setToken(String token) async {
    await SecureStorage.write('auth_token', token);
    dio.options.headers['Authorization'] = 'Bearer $token';
  }

  static Future<void> clearToken() async {
    await SecureStorage.delete('auth_token');
    dio.options.headers.remove('Authorization');
  }

  static Future<bool> isAuthenticated() async {
    final token = await SecureStorage.read('auth_token');
    return token != null && token.isNotEmpty;
  }

  static Future<String?> getToken() async {
    return await SecureStorage.read('auth_token');
  }

  // ✅ UPDATED: get method with query parameters support
  static Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await dio.get(
        endpoint,
        queryParameters: queryParameters,
      );

      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }

      return {
        'success': true,
        'data': response.data,
      };
    } on DioException catch (e) {
      debugPrint('❌ GET Error: ${e.message}');
      return _handleErrorResponse(e);
    }
  }

  // ✅ UPDATED: post method with proper return type
  static Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await dio.post(endpoint, data: data);

      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }

      return {
        'success': true,
        'data': response.data,
      };
    } on DioException catch (e) {
      debugPrint('❌ POST Error: ${e.message}');
      return _handleErrorResponse(e);
    }
  }

  // ✅ UPDATED: put method with proper return type
  static Future<Map<String, dynamic>> put(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await dio.put(endpoint, data: data);

      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }

      return {
        'success': true,
        'data': response.data,
      };
    } on DioException catch (e) {
      debugPrint('❌ PUT Error: ${e.message}');
      return _handleErrorResponse(e);
    }
  }

  // ✅ UPDATED: patch method with proper return type
  static Future<Map<String, dynamic>> patch(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await dio.patch(endpoint, data: data);

      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }

      return {
        'success': true,
        'data': response.data,
      };
    } on DioException catch (e) {
      debugPrint('❌ PATCH Error: ${e.message}');
      return _handleErrorResponse(e);
    }
  }

  // ✅ UPDATED: delete method with proper return type
  static Future<Map<String, dynamic>> delete(String endpoint) async {
    try {
      final response = await dio.delete(endpoint);

      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }

      return {
        'success': true,
        'data': response.data,
      };
    } on DioException catch (e) {
      debugPrint('❌ DELETE Error: ${e.message}');
      return _handleErrorResponse(e);
    }
  }

  // Helper method to handle error responses
  static Map<String, dynamic> _handleErrorResponse(DioException e) {
    if (e.response?.data is Map<String, dynamic>) {
      final errorData = e.response!.data as Map<String, dynamic>;
      return {
        'success': false,
        ...errorData,
        'statusCode': e.response?.statusCode,
      };
    }

    return {
      'success': false,
      'message': _handleError(e),
      'statusCode': e.response?.statusCode,
    };
  }

  // =======================
  // FILE UPLOADS
  // =======================

  static Future<dynamic> uploadFile(
    String endpoint, {
    required String filePath,
    required String fieldName,
    Map<String, dynamic>? fields,
    String method = 'post',
  }) async {
    try {
      final mimeType = lookupMimeType(filePath) ?? 'image/jpeg';
      final mimeSplit = mimeType.split('/');
      final filename = filePath.split('/').last;

      debugPrint('📤 Uploading file:');
      debugPrint('   Endpoint: $endpoint');
      debugPrint('   Field: $fieldName');
      debugPrint('   Filename: $filename');
      debugPrint('   MimeType: $mimeType');

      final multipartFile = await MultipartFile.fromFile(
        filePath,
        filename: filename,
        contentType: MediaType(mimeSplit[0], mimeSplit[1]),
      );

      final formMap = <String, dynamic>{
        fieldName: multipartFile,
        if (fields != null) ...fields,
        if (method.toLowerCase() == 'put') '_method': 'PUT',
      };

      final formData = FormData.fromMap(formMap);

      final response = await dio.post(
        endpoint,
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          headers: {
            'Accept': 'application/json',
          },
        ),
        onSendProgress: (sent, total) {
          if (total > 0) {
            final progress = (sent / total * 100).toStringAsFixed(0);
            debugPrint('📤 Upload progress: $progress%');
          }
        },
      );

      debugPrint('✅ Upload response: ${response.data}');
      return response.data;
    } on DioException catch (e) {
      debugPrint('❌ Upload error: ${e.message}');
      debugPrint('❌ Response data: ${e.response?.data}');
      debugPrint('❌ Status code: ${e.response?.statusCode}');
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

      for (int i = 0; i < photoPaths.length; i++) {
        final path = photoPaths[i];
        final mimeType = lookupMimeType(path) ?? 'image/jpeg';
        final mimeSplit = mimeType.split('/');
        final filename = path.split('/').last;

        formMap['photos[$i]'] = await MultipartFile.fromFile(
          path,
          filename: filename,
          contentType: MediaType(mimeSplit[0], mimeSplit[1]),
        );
      }

      final sigMime = lookupMimeType(signaturePath) ?? 'image/png';
      final sigSplit = sigMime.split('/');
      final sigFilename = signaturePath.split('/').last;

      formMap['signature'] = await MultipartFile.fromFile(
        signaturePath,
        filename: sigFilename,
        contentType: MediaType(sigSplit[0], sigSplit[1]),
      );

      final response = await dio.post(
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
    String method = 'post',
  }) async {
    try {
      if (method.toLowerCase() == 'put') {
        fields['_method'] = 'PUT';
      }

      final response = await dio.post(
        endpoint,
        data: FormData.fromMap(fields),
        options: Options(contentType: 'multipart/form-data'),
      );

      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  static Future<Response> downloadFile(
    String url,
    String savePath, {
    ProgressCallback? onReceiveProgress,
  }) async {
    try {
      return await dio.download(
        url,
        savePath,
        onReceiveProgress: onReceiveProgress,
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // =======================
  // ERROR HANDLING
  // =======================

  static String _handleError(DioException e) {
    if (e.response != null) {
      final statusCode = e.response?.statusCode;
      final data = e.response?.data;

      switch (statusCode) {
        case 301:
        case 302:
          return 'Redirect error. Check API URL (http vs https).';
        case 400:
          if (data is Map && data['errors'] != null) {
            final errors = data['errors'] as Map;
            final first = errors.values.first;
            if (first is List && first.isNotEmpty) {
              return first.first.toString();
            }
            return errors.toString();
          }
          return data?['message'] ?? 'Bad request (400)';
        case 401:
          return 'Unauthorized (401) - Please login again';
        case 403:
          return 'Forbidden (403) - You don\'t have permission';
        case 404:
          return 'Endpoint not found (404)';
        case 405:
          return 'Method not allowed (405) - Check HTTP method';
        case 422:
          if (data is Map && data['errors'] != null) {
            final errors = data['errors'] as Map;
            return errors.values.first.toString();
          }
          return data?['message'] ?? 'Validation error (422)';
        case 500:
          return 'Server error (500) - Please try again later';
        default:
          return 'HTTP $statusCode: ${data?['message'] ?? e.message}';
      }
    }

    if (e.type == DioExceptionType.connectionTimeout) {
      return 'Connection timeout - Server is slow';
    }
    if (e.type == DioExceptionType.sendTimeout) {
      return 'Send timeout - Request took too long';
    }
    if (e.type == DioExceptionType.receiveTimeout) {
      return 'Receive timeout - Server response too slow';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'No internet connection - Please check your network';
    }

    return e.message ?? 'Unknown error occurred';
  }
}
