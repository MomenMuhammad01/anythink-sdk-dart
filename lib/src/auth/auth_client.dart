import '../core/logging/sdk_logger.dart';
import 'models/session.dart';
import 'session_manager.dart';

/// Sign in, inspect the current session, and sign out.
final class AuthClient {
  AuthClient.internal(this._sessions, this._logger);

  final SessionManager _sessions;
  final SdkLogger _logger;

  /// The session held in memory, if any. A read can refresh an expired session.
  AnythinkSession? get session => _sessions.session;

  /// Exchanges project user credentials for an in-memory session.
  ///
  /// Throws an SDK exception if Anythink rejects the credentials or the
  /// request fails.
  Future<AnythinkSession> signIn({
    required String email,
    required String password,
  }) {
    _logger.log(LogComponent.auth, LogLevel.info, 'Signing in');
    return _sessions.signIn(email, password);
  }

  /// Clears the local session immediately and revokes its refresh token.
  ///
  /// A revocation failure is reported after the local session has cleared.
  Future<void> signOut() async {
    await _sessions.signOut();
    _logger.log(LogComponent.auth, LogLevel.info, 'Signed out');
  }
}
