import '../../core/exceptions/anythink_exception.dart';

/// A snapshot of the current session's access-token expiry.
final class AnythinkSession {
  const AnythinkSession._(this.expiresAt);

  /// The estimated access-token expiry in UTC, based on Anythink's lifetime.
  final DateTime expiresAt;
}

final class SessionTokens {
  const SessionTokens(this.accessToken, this.refreshToken, this.session);

  factory SessionTokens.fromResponse(Object? body) {
    if (body
        case {
          'access_token': final String access,
          'refresh_token': final String refresh,
          'expires_in': final int seconds,
        }
        when access.isNotEmpty && refresh.isNotEmpty && seconds > 0) {
      final expiresAt = DateTime.now().toUtc().add(Duration(seconds: seconds));
      return SessionTokens(access, refresh, AnythinkSession._(expiresAt));
    }
    throw const AnythinkResponseException(
      'Anythink returned an invalid session payload.',
    );
  }

  final String accessToken;
  final String refreshToken;
  final AnythinkSession session;
}
