/// Error API yang sudah dipetakan dari kontrak backend (PH13):
/// {success:false, message, errors?, code, request_id}
class ApiException implements Exception {
  ApiException(this.message, this.statusCode, {this.code, this.errors, this.requestId});

  final String message;
  final int statusCode;
  final String? code;
  final Map<String, dynamic>? errors;
  final String? requestId;

  bool get unauthorized => statusCode == 401;
  bool get forbidden => statusCode == 403;
  bool get notFound => statusCode == 404;
  bool get conflict => statusCode == 409;
  bool get validation => statusCode == 422;
  bool get rateLimited => statusCode == 429;
  bool get serverError => statusCode >= 500;

  @override
  String toString() => 'ApiException($statusCode/$code): $message';
}

/// Gagal level transport (timeout, tidak ada koneksi, DNS).
class NetworkException implements Exception {
  NetworkException(this.message);

  final String message;

  @override
  String toString() => 'NetworkException: $message';
}
