import 'package:dio/dio.dart';
import 'package:owvra/core/constants/app_strings.dart';

sealed class AppException implements Exception {
  const AppException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  factory AppException.fromDio(DioException e) => switch (e.type) {
        DioExceptionType.cancel => const DownloadCancelledException(),
        DioExceptionType.badResponse =>
          HttpStatusException(e.response?.statusCode ?? 0),
        _ => NetworkException(e),
      };

  @override
  String toString() => '$runtimeType: $message';
}

final class NetworkException extends AppException {
  const NetworkException([Object? cause])
      : super(AppStrings.errorNetwork, cause);
}

final class HttpStatusException extends AppException {
  HttpStatusException(this.statusCode)
      : super('${AppStrings.errorServer} ($statusCode)');
  final int statusCode;
}

final class CatalogParseException extends AppException {
  const CatalogParseException([Object? cause])
      : super(AppStrings.errorParse, cause);
}

final class StorageException extends AppException {
  const StorageException([Object? cause])
      : super(AppStrings.errorStorage, cause);
}

final class UnsafePathException extends AppException {
  const UnsafePathException([Object? cause])
      : super(AppStrings.errorUnsafePath, cause);
}

final class TooManyAssetsException extends AppException {
  const TooManyAssetsException() : super(AppStrings.errorTooMany);
}

final class DownloadCancelledException extends AppException {
  const DownloadCancelledException() : super(AppStrings.errorCancelled);
}

final class UnexpectedException extends AppException {
  const UnexpectedException([Object? cause])
      : super(AppStrings.errorUnexpected, cause);
}
