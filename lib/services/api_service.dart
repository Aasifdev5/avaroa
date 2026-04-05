import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import '../core/constants/api_constants.dart';

class ApiService {
  static final Dio _dio = Dio(BaseOptions(
    baseUrl: ApiConstants.baseUrl,
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 30),
    headers: {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    },
  ));

  static String? _token;

  static void setToken(String token) {
    _token = token;
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  static void clearToken() {
    _token = null;
    _dio.options.headers.remove('Authorization');
  }

  static String? get token => _token;

  // GET
  static Future<dynamic> get(String endpoint) async {
    try {
      final response = await _dio.get(endpoint);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // POST (JSON)
  static Future<dynamic> post(
      String endpoint, Map<String, dynamic> data) async {
    try {
      final response = await _dio.post(endpoint, data: data);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // PUT (JSON)
  static Future<dynamic> put(String endpoint, Map<String, dynamic> data) async {
    try {
      final response = await _dio.put(endpoint, data: data);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // DELETE
  static Future<dynamic> delete(String endpoint) async {
    try {
      final response = await _dio.delete(endpoint);
      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // MULTIPART: Upload single file (for documents)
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
        options: Options(
          contentType: 'multipart/form-data',
        ),
      );

      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // MULTIPART: Upload POD (photos + signature)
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

      // Add photos
      for (int i = 0; i < photoPaths.length; i++) {
        final path = photoPaths[i];
        final mimeType = lookupMimeType(path) ?? 'image/jpeg';
        final mimeSplit = mimeType.split('/');

        formMap['photos[$i]'] = await MultipartFile.fromFile(
          path,
          contentType: MediaType(mimeSplit[0], mimeSplit[1]),
        );
      }

      // Add signature
      final sigMime = lookupMimeType(signaturePath) ?? 'image/png';
      final sigMimeSplit = sigMime.split('/');

      formMap['signature'] = await MultipartFile.fromFile(
        signaturePath,
        contentType: MediaType(sigMimeSplit[0], sigMimeSplit[1]),
      );

      final formData = FormData.fromMap(formMap);

      final response = await _dio.post(
        endpoint,
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
        ),
      );

      return response.data;
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  // Error handler
  static String _handleError(DioException e) {
    if (e.response != null) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      return 'Error ${e.response?.statusCode}: ${e.message}';
    }
    return e.message ?? 'Unknown error occurred';
  }
}
