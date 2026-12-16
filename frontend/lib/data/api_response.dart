import 'package:dio/dio.dart';

import 'api_exception.dart';

/// Helpers to unwrap the API envelope: `{ success, message, data }`.
class ApiResponse {
  ApiResponse._();

  static dynamic unwrap(Response response) {
    final body = response.data;
    if (body is Map && body['data'] != null) return body['data'];
    return body;
  }

  static String message(Response response, [String fallback = 'Berhasil.']) {
    final body = response.data;
    if (body is Map && body['message'] is String) return body['message'] as String;
    return fallback;
  }

  static ApiException toException(Object error) {
    if (error is DioException) {
      final response = error.response;
      final status = response?.statusCode;
      final body = response?.data;

      if (body is Map) {
        final message = body['message'] is String
            ? body['message'] as String
            : _fallbackMessage(status);
        final rawErrors = body['errors'];
        final errors = <String, List<String>>{};
        if (rawErrors is Map) {
          rawErrors.forEach((key, value) {
            if (value is List) {
              errors[key.toString()] = value.map((e) => e.toString()).toList();
            } else if (value != null) {
              errors[key.toString()] = [value.toString()];
            }
          });
        }
        return ApiException(message, statusCode: status, errors: errors);
      }

      if (error.type == DioExceptionType.connectionTimeout) {
        return ApiException(
          'Koneksi ke server terlalu lama. Pastikan server aktif lalu coba lagi.',
          statusCode: status,
        );
      }
      if (error.type == DioExceptionType.sendTimeout) {
        return ApiException(
          'Gagal mengirim data ke server (timeout). Periksa jaringan lalu coba lagi.',
          statusCode: status,
        );
      }
      if (error.type == DioExceptionType.receiveTimeout) {
        return ApiException(
          'Server terlalu lama merespons. Coba lagi beberapa saat.',
          statusCode: status,
        );
      }
      if (error.type == DioExceptionType.connectionError) {
        return ApiException(
          'Server tidak dapat dihubungi. Pastikan API berjalan dan alamat server benar, lalu coba lagi.',
          statusCode: status,
        );
      }

      return ApiException(_fallbackMessage(status), statusCode: status);
    }
    return ApiException('Terjadi kesalahan tidak terduga. Silakan coba lagi.');
  }

  static String _fallbackMessage(int? status) {
    switch (status) {
      case 401:
        return 'Sesi Anda berakhir. Silakan login kembali.';
      case 403:
        return 'Anda tidak memiliki akses ke data ini.';
      case 404:
        return 'Data tidak ditemukan.';
      case 422:
        return 'Data yang dikirim tidak valid.';
      case 500:
        return 'Terjadi kesalahan pada server. Coba lagi.';
      default:
        return 'Terjadi kesalahan. Silakan coba lagi.';
    }
  }
}
