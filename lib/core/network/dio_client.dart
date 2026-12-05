import 'package:cliplingo/core/config/app_config.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Builds the shared [Dio] instance.
///
/// There is no auth interceptor: credentials are attached per request by
/// the data source that needs them (e.g. `TranscriptionApi`), so they can
/// never leak to another host. See ADR-0003.
Dio buildDio(AppConfig config) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      contentType: Headers.jsonContentType,
    ),
  );
  if (!kReleaseMode) {
    // Never log bodies or headers: they hold clip uploads, transcripts and
    // the API key (spec NFR5). Bodies are off by default in LogInterceptor;
    // keep them off.
    dio.interceptors.add(
      LogInterceptor(
        requestHeader: false,
        responseHeader: false,
        logPrint: (message) => debugPrint(message.toString()),
      ),
    );
  }
  return dio;
}
