import '../errors/app_failure.dart';

sealed class Result<T> {
  const Result();

  R fold<R>(
    R Function(AppFailure failure) onFailure,
    R Function(T value) onSuccess,
  );
}

final class Success<T> extends Result<T> {
  const Success(this.value);
  final T value;

  @override
  R fold<R>(
    R Function(AppFailure failure) onFailure,
    R Function(T value) onSuccess,
  ) =>
      onSuccess(value);
}

final class FailureResult<T> extends Result<T> {
  const FailureResult(this.failure);
  final AppFailure failure;

  @override
  R fold<R>(
    R Function(AppFailure failure) onFailure,
    R Function(T value) onSuccess,
  ) =>
      onFailure(failure);
}
