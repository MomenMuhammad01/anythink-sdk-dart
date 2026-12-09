import 'package:dio/dio.dart';

import 'auth/auth_client.dart';
import 'auth/session_manager.dart';
import 'core/config/anythink_config.dart';
import 'core/logging/sdk_logger.dart';
import 'core/network/api_client.dart';
import 'core/network/auth_interceptor.dart';
import 'entities/entity_client.dart';

/// A client for one Anythink project with its own in-memory session.
final class AnythinkClient {
  /// Creates an independent client for [config]'s project.
  factory AnythinkClient({required AnythinkConfig config}) =>
      createAnythinkClient(
        config,
        Dio(BaseOptions(connectTimeout: const Duration(seconds: 15))),
      );

  AnythinkClient._(this.auth, this._api, this._logger);

  /// Authentication and session operations for this project.
  final AuthClient auth;
  final ApiClient _api;
  final SdkLogger _logger;

  /// Selects an entity by its API [name], such as `notes`.
  EntityClient entity(String name) =>
      EntityClient.internal(_api, name, _logger);
}

AnythinkClient createAnythinkClient(
  AnythinkConfig config,
  Dio dio, {
  SdkLogger logger = const SdkLogger(),
}) {
  final api = ApiClient(config, dio, logger);
  final sessions = SessionManager(api, logger);
  dio.interceptors.add(AuthInterceptor(dio, sessions, api));
  logger.log(LogComponent.core, LogLevel.info, 'Client initialized');
  return AnythinkClient._(AuthClient.internal(sessions, logger), api, logger);
}
