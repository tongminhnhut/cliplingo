import 'package:cliplingo/core/config/app_config.dart';
import 'package:cliplingo/core/database/app_database.dart';
import 'package:cliplingo/core/network/dio_client.dart';
import 'package:cliplingo/features/clip_import/data/datasources/clip_picker_source.dart';
import 'package:cliplingo/features/clip_import/data/repositories/clip_import_repository_impl.dart';
import 'package:cliplingo/features/clip_import/domain/repositories/clip_import_repository.dart';
import 'package:cliplingo/features/clip_import/presentation/cubit/clip_import_cubit.dart';
import 'package:cliplingo/features/home/data/repositories/lesson_history_repository_impl.dart';
import 'package:cliplingo/features/home/domain/repositories/lesson_history_repository.dart';
import 'package:cliplingo/features/home/presentation/cubit/home_cubit.dart';
import 'package:cliplingo/features/lesson/data/datasources/clip_file_store.dart';
import 'package:cliplingo/features/lesson/data/datasources/clip_fingerprinter.dart';
import 'package:cliplingo/features/lesson/data/datasources/lesson_api.dart';
import 'package:cliplingo/features/lesson/data/datasources/transcription_api.dart';
import 'package:cliplingo/features/lesson/data/repositories/lesson_repository_impl.dart';
import 'package:cliplingo/features/lesson/data/repositories/saved_lesson_repository_impl.dart';
import 'package:cliplingo/features/lesson/data/repositories/transcription_repository_impl.dart';
import 'package:cliplingo/features/lesson/domain/entities/lesson_source.dart';
import 'package:cliplingo/features/lesson/domain/repositories/lesson_repository.dart';
import 'package:cliplingo/features/lesson/domain/repositories/saved_lesson_repository.dart';
import 'package:cliplingo/features/lesson/domain/repositories/transcription_repository.dart';
import 'package:cliplingo/features/lesson/presentation/cubit/lesson_cubit.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:logger/logger.dart';

final GetIt getIt = GetIt.instance;

/// Registers every dependency. Data sources and repositories are lazy
/// singletons; Cubits are factories (never singletons).
///
/// Tests call `getIt.reset()` in `tearDown`.
Future<void> configureDependencies(AppConfig config) async {
  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerLazySingleton<Logger>(
      () => Logger(level: kReleaseMode ? Level.warning : Level.debug),
    )
    ..registerLazySingleton<Dio>(() => buildDio(getIt()))
    // --- features/clip_import ---
    ..registerLazySingleton<ClipPickerSource>(ClipPickerSource.new)
    ..registerLazySingleton<ClipImportRepository>(
      () => ClipImportRepositoryImpl(getIt()),
    )
    ..registerFactory<ClipImportCubit>(() => ClipImportCubit(getIt()))
    // --- features/lesson ---
    // Transcription (ADR-0003, folded into lesson by ADR-0005).
    ..registerLazySingleton<TranscriptionApi>(() {
      final config = getIt<AppConfig>();
      return TranscriptionApi(
        getIt(),
        baseUrl: config.transcriptionBaseUrl,
        apiKey: config.transcriptionApiKey,
        model: config.transcriptionModel,
      );
    })
    ..registerLazySingleton<TranscriptionRepository>(
      () => TranscriptionRepositoryImpl(getIt(), logger: getIt()),
    )
    // Lesson generation (ADR-0004, ADR-0005).
    ..registerLazySingleton<LessonApi>(() {
      final config = getIt<AppConfig>();
      return LessonApi(
        getIt(),
        // Groq base URL and key, shared with transcription (ADR-0004).
        baseUrl: config.transcriptionBaseUrl,
        apiKey: config.transcriptionApiKey,
        model: config.lessonModel,
      );
    })
    ..registerLazySingleton<LessonRepository>(
      () => LessonRepositoryImpl(getIt(), logger: getIt()),
    )
    ..registerLazySingleton<AppDatabase>(
      AppDatabase.new,
      dispose: (db) => db.close(),
    )
    ..registerLazySingleton<ClipFingerprinter>(ClipFingerprinter.new)
    ..registerLazySingleton<ClipFileStore>(ClipFileStore.new)
    ..registerLazySingleton<SavedLessonRepository>(
      () => SavedLessonRepositoryImpl(getIt(), getIt(), getIt()),
    )
    ..registerLazySingleton<LessonHistoryRepository>(
      () => LessonHistoryRepositoryImpl(getIt(), logger: getIt()),
    )
    ..registerFactory<HomeCubit>(() => HomeCubit(getIt()))
    ..registerFactoryParam<LessonCubit, LessonSource, void>(
      (source, _) => LessonCubit(
        transcriptionRepository: getIt(),
        lessonRepository: getIt(),
        savedLessonRepository: getIt(),
        source: source,
      ),
    );
}
