# Core templates

Copy and adapt. Package import paths use `package:app/...` — replace `app` with the package name in `pubspec.yaml`.

## lib/core/error/result.dart
```dart
sealed class Result<T> {
  const Result();
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final Failure failure;
}
```
(import `failure.dart`)

## lib/core/error/failure.dart
```dart
import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  const Failure();

  @override
  List<Object?> get props => [];
}

final class NetworkFailure extends Failure {
  const NetworkFailure();
}

final class TimeoutFailure extends Failure {
  const TimeoutFailure();
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure();
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure();
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure();
}

final class ValidationFailure extends Failure {
  const ValidationFailure(this.fieldErrors);
  final Map<String, String> fieldErrors;

  @override
  List<Object?> get props => [fieldErrors];
}

final class ServerFailure extends Failure {
  const ServerFailure({this.statusCode, this.code});
  final int? statusCode;
  final String? code;

  @override
  List<Object?> get props => [statusCode, code];
}

final class UnknownFailure extends Failure {
  const UnknownFailure();
}
```

## lib/core/error/failure_message.dart (UI side)
```dart
import 'package:app/core/error/failure.dart';
import 'package:app/l10n/gen/app_localizations.dart'; // path depends on l10n.yaml

extension FailureMessage on Failure {
  String toMessage(AppLocalizations l10n) => switch (this) {
        NetworkFailure() => l10n.errorNoConnection,
        TimeoutFailure() => l10n.errorTimeout,
        UnauthorizedFailure() => l10n.errorSessionExpired,
        ForbiddenFailure() => l10n.errorForbidden,
        NotFoundFailure() => l10n.errorNotFound,
        ValidationFailure() => l10n.errorInvalidInput,
        ServerFailure() || UnknownFailure() => l10n.errorGeneric,
      };
}
```

## lib/core/network/dio_error_mapper.dart
```dart
import 'package:app/core/error/failure.dart';
import 'package:dio/dio.dart';

Failure mapDioException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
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
  // Adapt to your backend's error shape, e.g. {"errors": {"email": "taken"}}
  if (data is Map<String, dynamic> && data['errors'] is Map) {
    return (data['errors'] as Map).map((k, v) => MapEntry('$k', '$v'));
  }
  return const {};
}
```

## lib/core/config/app_config.dart
```dart
class AppConfig {
  const AppConfig({required this.baseUrl, required this.flavor});

  factory AppConfig.fromEnvironment() => const AppConfig(
        baseUrl: String.fromEnvironment('BASE_URL'),
        flavor: String.fromEnvironment('FLAVOR', defaultValue: 'dev'),
      );

  final String baseUrl;
  final String flavor;
}
```
`config/dev.json`: `{ "BASE_URL": "https://dev.api.example.com", "FLAVOR": "dev" }`

## lib/core/network/dio_client.dart
```dart
import 'package:app/core/config/app_config.dart';
import 'package:app/core/storage/token_storage.dart';
import 'package:dio/dio.dart';

Dio buildDio(AppConfig config, TokenStorage tokens) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      contentType: Headers.jsonContentType,
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokens.readAccessToken();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
    ),
  );
  // Add a refresh-token interceptor here if the API uses refresh tokens:
  // on 401 -> refresh once -> retry the original request -> otherwise clear session.
  return dio;
}
```

## lib/app/di.dart
```dart
import 'package:get_it/get_it.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies(AppConfig config) async {
  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerLazySingleton<TokenStorage>(SecureTokenStorage.new)
    ..registerLazySingleton<Dio>(() => buildDio(getIt(), getIt()))
    // --- features/orders ---
    ..registerLazySingleton<OrderApi>(() => OrderApi(getIt()))
    ..registerLazySingleton<OrderRepository>(() => OrderRepositoryImpl(getIt()))
    ..registerFactory<OrdersCubit>(() => OrdersCubit(getIt()));
}
```

## lib/app/router.dart
```dart
import 'package:go_router/go_router.dart';

final appRouter = GoRouter(
  initialLocation: '/orders',
  routes: [
    GoRoute(
      path: '/orders',
      builder: (context, state) => const OrdersPage(),
      routes: [
        GoRoute(
          path: ':id',
          builder: (context, state) => OrderDetailPage(id: state.pathParameters['id']!),
        ),
      ],
    ),
  ],
);
```

## lib/app/app.dart
```dart
import 'package:flutter/material.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerConfig: appRouter,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
```

## lib/app/bootstrap.dart + lib/main.dart
```dart
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies(AppConfig.fromEnvironment());
  runApp(const App());
}

// main.dart
void main() => bootstrap();
```
Run with `flutter run --dart-define-from-file=config/dev.json`.

## lib/core/l10n/l10n.dart
```dart
import 'package:flutter/widgets.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
```
(set `nullable-getter: false` in `l10n.yaml` so `of()` is non-null)
