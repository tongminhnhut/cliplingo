import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/home/domain/entities/learned_words_day.dart';
import 'package:cliplingo/features/home/domain/repositories/lesson_history_repository.dart';
import 'package:equatable/equatable.dart';

enum HomeStatus { loading, ready, failure }

final class HomeState extends Equatable {
  const HomeState.loading()
    : status = HomeStatus.loading,
      days = const [],
      failure = null;
  const HomeState.ready(this.days) : status = HomeStatus.ready, failure = null;
  const HomeState.failure(this.failure)
    : status = HomeStatus.failure,
      days = const [];

  final HomeStatus status;
  final List<LearnedWordsDay> days;
  final Failure? failure;

  @override
  List<Object?> get props => [status, days, failure];
}

final class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._repository) : super(const HomeState.loading());

  final LessonHistoryRepository _repository;
  StreamSubscription<Result<List<LearnedWordsDay>>>? _subscription;

  void start() {
    _subscription ??= _repository.watchByDay().listen((result) {
      emit(switch (result) {
        Ok(:final value) => HomeState.ready(value),
        Err(:final failure) => HomeState.failure(failure),
      });
    });
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await super.close();
  }
}
