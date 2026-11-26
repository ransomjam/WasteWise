import 'package:dio/dio.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;
  final List<dynamic>? details;

  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.details,
  });

  factory ApiException.fromDioError(DioException err) {
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout) {
      return const ApiException(
        message: 'Connection timed out. Please check your internet connection.',
        code: 'TIMEOUT',
      );
    }

    if (err.type == DioExceptionType.connectionError) {
      return const ApiException(
        message: 'Unable to reach WasteWise servers. Check your network or API URL.',
        code: 'NO_CONNECTION',
      );
    }

    final data = err.response?.data;
    if (data is Map<String, dynamic>) {
      return ApiException(
        message: (data['message'] as String?) ?? 'Request failed',
        statusCode: err.response?.statusCode,
        code: data['code'] as String?,
        details: data['details'] as List<dynamic>?,
      );
    }

    return ApiException(
      message: err.message ?? 'Unexpected network error',
      statusCode: err.response?.statusCode,
    );
  }

  @override
  String toString() => message;
}
