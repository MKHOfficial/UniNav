import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_store.dart';

const _configuredApiBase = String.fromEnvironment('UNINAV_API');

String get apiBase {
  if (_configuredApiBase.isNotEmpty) return _configuredApiBase;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8000';
  }
  return 'http://127.0.0.1:8000';
}

class Api {
  static Future<Map<String, dynamic>> get(
    String path, {
    bool authenticated = true,
  }) async {
    final response = await http
        .get(
          Uri.parse('$apiBase$path'),
          headers: await _headers(authenticated: authenticated),
        )
        .timeout(const Duration(seconds: 12));
    final data = _decodeResponse(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, data['detail']);
    }
    return data;
  }

  static Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool authenticated = true,
  }) async {
    final response = await http
        .post(
          Uri.parse('$apiBase$path'),
          headers: await _headers(authenticated: authenticated),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 12));
    final data = _decodeResponse(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, data['detail']);
    }
    return data;
  }

  static Future<Map<String, dynamic>> postImage(
    String path,
    XFile image,
  ) async {
    final request = http.MultipartRequest('POST', Uri.parse('$apiBase$path'))
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          await image.readAsBytes(),
          filename: image.name,
        ),
      );
    final token = await AuthStore.instance.readAccessToken();
    if (token != null) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    final streamedResponse = await request.send().timeout(
      const Duration(seconds: 12),
    );
    final response = await http.Response.fromStream(streamedResponse)
        .timeout(const Duration(seconds: 12));
    final data = _decodeResponse(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, data['detail']);
    }
    return data;
  }

  static Future<Map<String, String>> _headers({
    required bool authenticated,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authenticated) {
      final token = await AuthStore.instance.readAccessToken();
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Map<String, dynamic> _decodeResponse(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException('API response must be a JSON object.');
    }
    return Map<String, dynamic>.from(decoded);
  }
}

class ApiException implements Exception {
  final int statusCode;
  final Object? detail;

  const ApiException(this.statusCode, this.detail);

  @override
  String toString() {
    if (detail is String) return detail as String;
    if (detail is Map) {
      final values = detail as Map;
      return (values['message'] ?? values['detail'] ?? detail).toString();
    }
    return 'API error $statusCode${detail == null ? '' : ': $detail'}';
  }
}
