import 'package:dio/dio.dart';

import '../../auth/models/session.dart';
import '../../auth/session_manager.dart';
import 'api_client.dart';

typedef _RequestSession = ({
  ActiveSession active,
  SessionTokens tokens,
  bool replayed,
});

final class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._dio, this._sessions, this._api);

  final Dio _dio;
  final SessionManager _sessions;
  final ApiClient _api;
  final _requestSessions = Expando<_RequestSession>();

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (ApiRoute.of(options)?.requiresSession == true) {
      var session = _requestSessions[options];
      if (session == null) {
        final active = _sessions.requireSession();
        final pending = _sessions.pendingRefresh(active);
        final tokens = pending == null ? active.tokens : await pending;
        session = (active: active, tokens: tokens, replayed: false);
        _requestSessions[options] = session;
      }
      _sessions.ensureCurrent(session.active);

      options.headers['Authorization'] = 'Bearer ${session.tokens.accessToken}';
    }
    _api.logRequest(options);
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    final sent = _requestSessions[options];
    if (sent == null) {
      handler.next(response);
      return;
    }
    _sessions.ensureCurrent(sent.active);
    // Only reads are safe to replay automatically.
    if (response.statusCode != 401 ||
        sent.replayed ||
        options.method != 'GET') {
      handler.next(response);
      return;
    }

    _api.logRetry(response);
    final tokens = await _sessions.refresh(sent.active, sent.tokens);
    _sessions.ensureCurrent(sent.active);
    final replay = options.copyWith();
    _requestSessions[replay] = (
      active: sent.active,
      tokens: tokens,
      replayed: true,
    );
    handler.resolve(await _dio.fetch<dynamic>(replay));
  }
}
