// lib/services/api_service.dart
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import '../../core/utils/dio_client.dart';

class ApiService {
  static Dio get dio => DioClient.instance;

  // =======================
  // INIT (CRITICAL)
  // =======================
  static Future<void> initialize() async {
    await DioClient.initialize();
    debugPrint('✅ ApiService initialized');
  }

  // =======================
  // TOKEN HELPERS (FIXED)
  // =======================
  static Future<void> setToken(String token) async {
    await DioClient.setAuthToken(token);
    debugPrint('🔑 Token saved via DioClient');
  }

  static Future<void> clearToken() async {
    await DioClient.clearAuthToken();
    debugPrint('🗑️ Token cleared');
  }

  static Future<String?> getToken() async {
    try {
      // First try to get from DioClient's current token
      String? token = DioClient.currentToken;

      if (token != null && token.isNotEmpty) {
        debugPrint(
            '🔑 Token retrieved from memory: ${token.substring(0, token.length > 20 ? 20 : token.length)}...');
        return token;
      }

      // If not in memory, check if authenticated (this will load from storage)
      final isAuth = await DioClient.isAuthenticated();
      if (isAuth) {
        token = DioClient.currentToken;
        if (token != null) {
          debugPrint('🔑 Token loaded from storage');
          return token;
        }
      }

      debugPrint('⚠️ No token available');
      return null;
    } catch (e) {
      debugPrint('❌ Error getting token: $e');
      return null;
    }
  }

  static Future<bool> isAuthenticated() async {
    final isAuth = await DioClient.isAuthenticated();
    debugPrint('🔐 Auth check: $isAuth');
    return isAuth;
  }

  // =======================
  // BASIC REQUESTS
  // =======================

  static Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      debugPrint('📤 GET $endpoint');
      final response = await dio.get(
        endpoint,
        queryParameters: queryParameters,
      );
      debugPrint(
          '📥 Response ${response.statusCode}: ${response.data.runtimeType}');
      return response.data;
    } on DioException catch (e) {
      final errorMsg = _handleError(e);
      debugPrint('❌ GET $endpoint failed: $errorMsg');
      throw Exception(errorMsg);
    }
  }

  static Future<dynamic> post(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    try {
      debugPrint('📤 POST $endpoint');
      final response = await dio.post(endpoint, data: data);
      debugPrint('📥 Response ${response.statusCode}');
      return response.data;
    } on DioException catch (e) {
      final errorMsg = _handleError(e);
      debugPrint('❌ POST $endpoint failed: $errorMsg');
      throw Exception(errorMsg);
    }
  }

  static Future<dynamic> put(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    try {
      debugPrint('📤 PUT $endpoint');
      final response = await dio.put(endpoint, data: data);
      return response.data;
    } on DioException catch (e) {
      throw Exception(_handleError(e));
    }
  }

  static Future<dynamic> delete(String endpoint) async {
    try {
      debugPrint('📤 DELETE $endpoint');
      final response = await dio.delete(endpoint);
      return response.data;
    } on DioException catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // =======================
  // FILE UPLOAD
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

      final file = await MultipartFile.fromFile(
        filePath,
        filename: filePath.split('/').last,
        contentType: MediaType(mimeSplit[0], mimeSplit[1]),
      );

      final formData = FormData.fromMap({
        fieldName: file,
        if (fields != null) ...fields,
      });

      final request = method.toLowerCase() == 'put' ? dio.put : dio.post;

      final response = await request(
        endpoint,
        data: formData,
        options: Options(headers: {'Accept': 'application/json'}),
      );

      return response.data;
    } on DioException catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // =======================
  // MULTIPLE FILE UPLOAD
  // =======================
  static Future<dynamic> uploadMultipleFiles(
    String endpoint, {
    required Map<String, dynamic> fields,
    String method = 'post',
  }) async {
    try {
      final formData = FormData.fromMap(fields);
      final request = method.toLowerCase() == 'put' ? dio.put : dio.post;
      final response = await request(endpoint, data: formData);
      return response.data;
    } on DioException catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // =======================
  // POD UPLOAD
  // =======================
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
        final mime = lookupMimeType(path) ?? 'image/jpeg';
        final split = mime.split('/');

        formMap['photos[$i]'] = await MultipartFile.fromFile(
          path,
          filename: path.split('/').last,
          contentType: MediaType(split[0], split[1]),
        );
      }

      final sigMime = lookupMimeType(signaturePath) ?? 'image/png';
      final sigSplit = sigMime.split('/');

      formMap['signature'] = await MultipartFile.fromFile(
        signaturePath,
        filename: signaturePath.split('/').last,
        contentType: MediaType(sigSplit[0], sigSplit[1]),
      );

      final response = await dio.post(
        endpoint,
        data: FormData.fromMap(formMap),
      );

      return response.data;
    } on DioException catch (e) {
      throw Exception(_handleError(e));
    }
  }

  // =======================
  // ERROR HANDLING
  // =======================
  static String _handleError(DioException e) {
    debugPrint('🔥 Handling DioException:');
    debugPrint('   Type: ${e.type}');
    debugPrint('   Message: ${e.message}');
    debugPrint('   StatusCode: ${e.response?.statusCode}');

    if (e.type == DioExceptionType.connectionError) {
      final errorStr = e.error.toString().toLowerCase();

      if (errorStr.contains('connection refused')) {
        return 'Servidor no disponible (Connection refused). Verifica que el servidor esté activo o que la URL sea correcta.';
      }
      if (errorStr.contains('failed host lookup') ||
          errorStr.contains('nxdomain')) {
        return 'No se pudo resolver el servidor. Verifica tu conexión a internet.';
      }
      if (errorStr.contains('timed out') || errorStr.contains('timeout')) {
        return 'Tiempo de espera agotado. El servidor no responde.';
      }
      if (errorStr.contains('no route to host')) {
        return 'No se puede conectar al servidor. Verifica la URL y puerto.';
      }
      if (e.error is SocketException) {
        return 'Error de conexión de red. Verifica tu WiFi o datos móviles.';
      }
      return 'Error de conexión: ${e.message}';
    }

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Tiempo de espera agotado. Intenta de nuevo.';
    }

    if (e.response != null) {
      final statusCode = e.response?.statusCode;
      final data = e.response?.data;

      String? message;
      if (data is Map<String, dynamic>) {
        message = data['message'] ?? data['error'];
      } else if (data is String) {
        message = data;
      }

      switch (statusCode) {
        case 400:
          return message ?? 'Solicitud incorrecta';
        case 401:
          return 'Sesión expirada - Por favor inicia sesión nuevamente';
        case 403:
          return 'Acceso denegado';
        case 404:
          return 'Recurso no encontrado';
        case 422:
          return message ?? 'Error de validación';
        case 500:
          return 'Error interno del servidor';
        case 502:
          return 'Servidor no disponible (Bad Gateway)';
        case 503:
          return 'Servicio en mantenimiento';
        default:
          return message ?? 'Error HTTP $statusCode';
      }
    }

    if (e.type == DioExceptionType.badResponse) {
      return 'Respuesta inválida del servidor';
    }
    if (e.type == DioExceptionType.cancel) {
      return 'Solicitud cancelada';
    }
    if (e.type == DioExceptionType.unknown) {
      if (e.error is SocketException) {
        return 'Error de conexión de red';
      }
      return e.message ?? 'Error desconocido';
    }

    return e.message ?? 'Error de conexión';
  }
}
