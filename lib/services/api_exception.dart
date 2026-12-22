class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final Map<String, List<String>> fieldErrors;
  final bool isNetworkError;
  final int? retryAfterSeconds;

  const ApiException({
    this.statusCode,
    required this.message,
    this.fieldErrors = const {},
    this.isNetworkError = false,
    this.retryAfterSeconds,
  });

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isValidationError => statusCode == 422;
  bool get isRateLimited => statusCode == 429;
  bool get isServerError => statusCode != null && statusCode! >= 500;

  /// True when the failure is transient (offline, timeout, 5xx) and safe to retry later.
  bool get isRetryable => isNetworkError || isServerError || isRateLimited;

  String? get firstFieldError {
    for (final list in fieldErrors.values) {
      if (list.isNotEmpty) return list.first;
    }
    return null;
  }

  String get detailedMessage {
    final first = firstFieldError;
    if (first != null && first.isNotEmpty && !message.contains(first)) {
      return first;
    }
    return message;
  }

  @override
  String toString() => 'ApiException($statusCode): $detailedMessage';
}
