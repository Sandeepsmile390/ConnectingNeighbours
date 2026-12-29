import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../config/app_config.dart';

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required Future<String?> Function() tokenGetter,
    VoidCallback? onUnauthorized,
  })  : _tokenGetter = tokenGetter,
        _onUnauthorized = onUnauthorized {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.normalizedApiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        extra: const {'withCredentials': true},
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenGetter();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          if (kIsWeb) {
            options.extra['withCredentials'] = true;
          }
          handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.contains('/auth/me')) {
            _onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Future<String?> Function() _tokenGetter;
  final VoidCallback? _onUnauthorized;
  late final Dio _dio;

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic data)? parser,
  }) async {
    return _request(
      () => _dio.get<dynamic>(path, queryParameters: queryParameters),
      parser: parser,
    );
  }

  Future<T> post<T>(
    String path, {
    Object? data,
    T Function(dynamic data)? parser,
  }) async {
    return _request(
      () => _dio.post<dynamic>(path, data: data),
      parser: parser,
    );
  }

  Future<T> put<T>(
    String path, {
    Object? data,
    T Function(dynamic data)? parser,
  }) async {
    return _request(
      () => _dio.put<dynamic>(path, data: data),
      parser: parser,
    );
  }

  Future<T> patch<T>(
    String path, {
    Object? data,
    T Function(dynamic data)? parser,
  }) async {
    return _request(
      () => _dio.patch<dynamic>(path, data: data),
      parser: parser,
    );
  }

  Future<void> delete(String path) async {
    await _request<void>(() => _dio.delete<dynamic>(path));
  }

  Future<T> _request<T>(
    Future<Response<dynamic>> Function() call, {
    T Function(dynamic data)? parser,
  }) async {
    try {
      final response = await call();
      final body = response.data;
      if (parser != null) return parser(body);
      return body as T;
    } on DioException catch (e) {
      throw _mapError(e);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: e.toString());
    }
  }

  ApiException _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return const ApiException(
        message: 'Unable to reach the server. Check your internet connection.',
        isNetworkError: true,
      );
    }

    String? serverMessage;
    if (data is Map) {
      final raw = data['error'] ?? data['message'];
      if (raw is String && raw.trim().isNotEmpty) {
        serverMessage = raw.trim();
      }
      final details = data['details'];
      if (serverMessage == 'Validation error' &&
          details is List &&
          details.isNotEmpty) {
        final first = details.first;
        if (first is Map && first['message'] is String) {
          serverMessage = first['message'] as String;
        }
      }
    } else if (data is String && data.trim().isNotEmpty && data.length < 220) {
      serverMessage = data.trim();
    }

    final fallback = switch (status) {
      400 => 'Please check your input and try again.',
      401 => 'Please sign in again to continue.',
      403 => 'You do not have permission for this action.',
      404 => 'The requested item was not found.',
      409 => 'This record already exists.',
      429 => 'Too many requests. Please pause a moment.',
      int s when s >= 500 => 'Server issue. Please try again shortly.',
      _ => 'Something went wrong. Please try again.',
    };

    return ApiException(
      message: serverMessage ?? fallback,
      statusCode: status,
    );
  }
}

