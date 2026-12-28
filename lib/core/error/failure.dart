enum FailureType {
  offline,
  timeout,
  unauthorized,
  forbidden,
  notFound,
  invalidRequest,
  rateLimited,
  server,
  cancelled,
  unexpected,
}

/// An error that is safe to show to students.
class Failure implements Exception {
  const Failure(this.type, this.message);

  final FailureType type;
  final String message;

  /// Whether trying the same request again could succeed.
  bool get canRetry => switch (type) {
    FailureType.offline ||
    FailureType.timeout ||
    FailureType.rateLimited ||
    FailureType.server ||
    FailureType.unexpected => true,
    _ => false,
  };

  @override
  String toString() => 'Failure(${type.name}): $message';
}
