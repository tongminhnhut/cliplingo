import 'package:cliplingo/core/error/failure.dart';
import 'package:dio/dio.dart';

/// Maps a [DioException] to a generic [Failure]. Provider-specific status
/// codes are pre-mapped by the repository before falling back to this.
Failure mapDioException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const TimeoutFailure();
    case DioExceptionType.connectionError:
      return const NetworkFailure();
    case DioExceptionType.badResponse:
      final status = e.response?.statusCode;
      return switch (status) {
        401 => const UnauthorizedFailure(),
        403 => const ForbiddenFailure(),
        404 => const NotFoundFailure(),
        400 || 422 => ValidationFailure(_fieldErrors(e.response?.data)),
        _ => ServerFailure(statusCode: status),
      };
    case DioExceptionType.cancel:
    case DioExceptionType.badCertificate:
    case DioExceptionType.unknown:
      return const UnknownFailure();
  }
}

Map<String, String> _fieldErrors(Object? data) {
  // Shape: {"errors": {"email": "taken"}}. Other shapes yield no field errors.
  if (data is Map<String, dynamic> && data['errors'] is Map) {
    return (data['errors'] as Map).map((k, v) => MapEntry('$k', '$v'));
  }
  return const {};
}
