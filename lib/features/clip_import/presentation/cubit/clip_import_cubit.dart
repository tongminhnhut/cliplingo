import 'package:bloc/bloc.dart';
import 'package:cliplingo/core/error/failure.dart';
import 'package:cliplingo/core/error/result.dart';
import 'package:cliplingo/features/clip_import/domain/entities/imported_clip.dart';
import 'package:cliplingo/features/clip_import/domain/entities/supported_clip_formats.dart';
import 'package:cliplingo/features/clip_import/domain/repositories/clip_import_repository.dart';
import 'package:equatable/equatable.dart';

part 'clip_import_state.dart';

class ClipImportCubit extends Cubit<ClipImportState> {
  ClipImportCubit(this._repository) : super(const ClipImportState());

  final ClipImportRepository _repository;

  /// Ignored while status == picking.
  /// picking -> Ok(null): restore status (selected if clip != null, else
  ///                      initial), failure cleared, duration kept
  ///         -> Ok(clip): status selected, clip replaced, duration cleared,
  ///                      failure cleared
  ///         -> Err(f):   status failure, failure = f, clip unchanged
  Future<void> pickClip() async {
    if (state.status == ClipImportStatus.picking) return;
    emit(state.copyWith(status: ClipImportStatus.picking, failure: () => null));

    final result = await _repository.pickClip();
    if (isClosed) return;

    switch (result) {
      case Ok(value: null):
        emit(
          state.copyWith(
            status: state.clip != null
                ? ClipImportStatus.selected
                : ClipImportStatus.initial,
          ),
        );
      case Ok(value: final clip):
        emit(
          state.copyWith(
            status: ClipImportStatus.selected,
            clip: () => clip,
            duration: () => null,
          ),
        );
      case Err(:final failure):
        emit(
          state.copyWith(
            status: ClipImportStatus.failure,
            failure: () => failure,
          ),
        );
    }
  }

  /// Called by the UI when the player has initialized the current clip.
  /// Ignored unless status == selected && clip != null.
  /// duration <= maxClipDuration -> duration set (video shown, confirm on)
  /// duration >  maxClipDuration -> status failure,
  ///                                failure = ClipExceedsLimitFailure,
  ///                                clip and duration cleared
  void previewLoaded(Duration duration) {
    if (state.status != ClipImportStatus.selected || state.clip == null) return;

    if (duration <= maxClipDuration) {
      emit(state.copyWith(duration: () => duration));
    } else {
      emit(
        state.copyWith(
          status: ClipImportStatus.failure,
          failure: () => const ClipExceedsLimitFailure(),
          clip: () => null,
          duration: () => null,
        ),
      );
    }
  }

  /// Called by the UI when the video player fails to initialize the clip.
  /// status failure, failure = UnplayableClipFailure, clip and duration
  /// cleared.
  void previewFailed() {
    emit(
      state.copyWith(
        status: ClipImportStatus.failure,
        failure: () => const UnplayableClipFailure(),
        clip: () => null,
        duration: () => null,
      ),
    );
  }

  /// Only when status == selected && clip != null && duration != null
  /// -> status confirmed.
  void confirm() {
    if (state.status != ClipImportStatus.selected ||
        state.clip == null ||
        state.duration == null) {
      return;
    }
    emit(state.copyWith(status: ClipImportStatus.confirmed));
  }

  /// Called by the UI after returning from the next-step route.
  /// confirmed -> selected.
  void confirmationHandled() {
    if (state.status != ClipImportStatus.confirmed) return;
    emit(state.copyWith(status: ClipImportStatus.selected));
  }
}
