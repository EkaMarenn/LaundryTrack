import '../data/api_exception.dart';
import '../data/api_response.dart';

/// Converts any caught error into a readable Indonesian message.
String readableError(Object error) {
  if (error is ApiException) return error.message;
  return ApiResponse.toException(error).message;
}

