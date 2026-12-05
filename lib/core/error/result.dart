import 'package:cliplingo/core/error/failure.dart';

/// Outcome of a repository call. Repositories return `Future<Result<T>>`
/// and never throw to the presentation layer.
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
