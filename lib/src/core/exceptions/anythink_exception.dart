/// A failure reported by the SDK or the Anythink API.
sealed class AnythinkException implements Exception {
  const AnythinkException(this.message, {this.statusCode, this.traceId});

  /// The server's message, or a description supplied by the SDK.
  final String message;

  /// The HTTP status, when associated with an HTTP error response.
  final int? statusCode;

  /// The response body trace ID or the `x-correlation-id` header, if present.
  final String? traceId;

  @override
  String toString() => '$runtimeType: $message';
}

/// Credentials or a session were missing, rejected, or superseded.
final class AnythinkAuthException extends AnythinkException {
  const AnythinkAuthException(super.message, {super.statusCode, super.traceId});
}

/// The API rejected the request as invalid.
final class AnythinkValidationException extends AnythinkException {
  AnythinkValidationException(
    super.message, {
    super.statusCode,
    super.traceId,
    required Map<String, List<String>> fieldErrors,
  }) : fieldErrors = Map.unmodifiable({
         for (final entry in fieldErrors.entries)
           entry.key: List<String>.unmodifiable(entry.value),
       });

  /// Validation messages by field name, when supplied by Anythink.
  final Map<String, List<String>> fieldErrors;
}

/// A connection, TLS, or timeout failure.
final class AnythinkNetworkException extends AnythinkException {
  const AnythinkNetworkException(super.message);
}

/// The API returned an unsuccessful HTTP status.
final class AnythinkApiException extends AnythinkException {
  const AnythinkApiException(
    super.message, {
    required int super.statusCode,
    super.traceId,
    this.retryAfter,
  });

  /// The delay suggested by the server, when included with a rate-limit error.
  final Duration? retryAfter;
}

/// A successful response did not contain the expected data.
final class AnythinkResponseException extends AnythinkException {
  const AnythinkResponseException(super.message);
}
