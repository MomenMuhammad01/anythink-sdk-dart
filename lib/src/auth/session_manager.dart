import '../core/exceptions/anythink_exception.dart';
import '../core/logging/sdk_logger.dart';
import '../core/network/api_client.dart';
import 'models/session.dart';

final class SessionManager {
  SessionManager(this._api, this._logger);

  final ApiClient _api;
  final SdkLogger _logger;
  ActiveSession? _current;
  int _authRevision = 0;

  AnythinkSession? get session => _current?.tokens.session;

  Future<AnythinkSession> signIn(String email, String password) async {
    final revision = ++_authRevision;
    final tokens = await _api.post(ApiRoute.signIn, {
      'email': email,
      'password': password,
    }, SessionTokens.fromResponse);
    if (revision != _authRevision) {
      _logger.log(
        LogComponent.session,
        LogLevel.error,
        _changedSession.message,
      );
      throw _changedSession;
    }
    _current = ActiveSession(tokens);
    _logger.log(LogComponent.session, LogLevel.info, 'Session established');
    return tokens.session;
  }

  Future<void> signOut() async {
    final active = _current;
    _current = null;
    _authRevision++;
    if (active == null) return;

    // A refresh already sent can rotate the token while sign-out is clearing it.
    try {
      await active.refreshInFlight;
    } on AnythinkAuthException catch (error) {
      if (error.statusCode == 401) return;
      rethrow;
    } on AnythinkException {
      // Revocation can still succeed with the last token we received.
    }
    await _api.post<void>(ApiRoute.signOut, {
      'token': active.tokens.refreshToken,
    }, (_) {});
  }

  ActiveSession requireSession() =>
      _current ??
      (throw const AnythinkAuthException('Sign in to read records.'));

  void ensureCurrent(ActiveSession active) {
    if (!identical(_current, active)) throw _changedSession;
  }

  Future<SessionTokens>? pendingRefresh(ActiveSession active) {
    final pending = active.refreshInFlight;
    if (pending != null) {
      _logger.log(
        LogComponent.session,
        LogLevel.debug,
        'Request awaiting in-flight refresh',
      );
    }
    return pending;
  }

  Future<SessionTokens> refresh(
    ActiveSession active,
    SessionTokens rejected,
  ) async {
    ensureCurrent(active);
    // A late 401 can arrive after another request already rotated this pair.
    if (!identical(active.tokens, rejected)) return active.tokens;
    return pendingRefresh(active) ?? (active.refreshInFlight = _rotate(active));
  }

  Future<SessionTokens> _rotate(ActiveSession active) async {
    final expired = !active.tokens.session.expiresAt.isAfter(DateTime.now());
    _logger.log(
      LogComponent.session,
      LogLevel.warning,
      expired
          ? 'Access token expired. Refreshing session'
          : 'Refreshing session after HTTP 401',
    );
    try {
      final tokens = await _api.post(ApiRoute.refresh, {
        'token': active.tokens.refreshToken,
      }, SessionTokens.fromResponse);
      active.tokens = tokens;
      _logger.log(LogComponent.session, LogLevel.info, 'Session refreshed');
      return tokens;
    } on AnythinkException catch (error) {
      if (identical(_current, active) &&
          (error.statusCode == 401 || error is AnythinkResponseException)) {
        _current = null;
        _logger.log(LogComponent.session, LogLevel.info, 'Session cleared');
      }
      rethrow;
    } finally {
      active.refreshInFlight = null;
    }
  }

  static const _changedSession = AnythinkAuthException(
    'The session changed while the request was running.',
  );
}

final class ActiveSession {
  ActiveSession(this.tokens);

  SessionTokens tokens;
  Future<SessionTokens>? refreshInFlight;
}
