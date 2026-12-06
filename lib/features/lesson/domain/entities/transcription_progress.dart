import 'package:equatable/equatable.dart';

enum TranscriptionStage { preparingAudio, uploading, processing }

final class TranscriptionProgress extends Equatable {
  const TranscriptionProgress(this.stage, {this.fraction});

  final TranscriptionStage stage;
  final double? fraction;

  @override
  List<Object?> get props => [stage, fraction];
}
