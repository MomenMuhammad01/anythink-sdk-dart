import 'dart:convert';

import 'package:dio/dio.dart';

import '../config/anythink_config.dart';
import '../exceptions/anythink_exception.dart';
import '../logging/sdk_logger.dart';

enum ApiRoute {
  signIn('POST', '/auth/v1/token', requiresSession: false),
  refresh('POST', '/auth/v1/refresh', requiresSession: false),
  signOut('POST', '/auth/v1/logout', requiresSession: false),
  entityItems('GET', '/entities/{entity}/items', requiresSession: true);

  const ApiRoute(this.method, this.path, {required this.requiresSession});

  final String method;
  final String path;
  final bool requiresSession;

  static const _key = 'anythink.route';

  static ApiRoute? of(RequestOptions options) =>
      options.extra[_key] as ApiRoute?;
}

final class ApiClient {
  ApiClient(this._config, this._dio, this._logger) {
    if (!_logger.enabled) return;

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (ApiRoute.of(options) != null) {
            _timers[options] = Stopwatch()..start();
          }
          handler.next(options);
        },
      ),
    );
  }

  final AnythinkConfig _config;
  final Dio _dio;
  final SdkLogger _logger;
  final _timers = Expando<Stopwatch>();

  void logRequest(RequestOptions options) {
    final timer = _timers[options];
    if (timer == null) return;
    _logHttp(
      'Request · ${options.method}',
      options.uri,
      LogLevel.info,
      headers: options.headers,
      body: options.data,
      contentType: options.contentType,
    );
    timer.reset();
  }

  Future<T> post<T>(
    ApiRoute route,
    Map<String, Object?> body,
    T Function(Object?) readBody,
  ) => _request(route, body: body, readBody: readBody);

  Future<T> getEntityItems<T>(
    String entityName,
    Map<String, Object?> query,
    T Function(Object?) readBody,
  ) => _request(
    ApiRoute.entityItems,
    entityName: entityName,
    query: query,
    readBody: readBody,
  );

  Future<T> _request<T>(
    ApiRoute route, {
    String? entityName,
    Map<String, Object?>? body,
    Map<String, Object?>? query,
    required T Function(Object?) readBody,
  }) async {
    final path = entityName == null
        ? route.path
        : route.path.replaceFirst('{entity}', Uri.encodeComponent(entityName));
    final uri = _config.apiOrigin.resolve('/org/${_config.projectId}$path');
    final Response<String> response;
    try {
      response = await _dio.request<String>(
        uri.toString(),
        data: body,
        queryParameters: query,
        options: Options(
          method: route.method,
          extra: {ApiRoute._key: route},
          contentType: body == null ? null : Headers.jsonContentType,
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (_) => true,
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
    } on DioException catch (error) {
      final cause = error.error;
      if (cause is AnythinkException) {
        // Refresh failures are reported by the request that performed the refresh.
        if (cause is AnythinkAuthException && cause.statusCode == null) {
          _logResponse(
            error.requestOptions,
            LogLevel.error,
            detail: cause.message,
          );
        }
        Error.throwWithStackTrace(cause, error.stackTrace);
      }
      final failure = AnythinkNetworkException(_networkMessage(error));
      _logResponse(
        error.requestOptions,
        LogLevel.error,
        errorType: error.type.name,
        detail: error.message == null
            ? failure.message
            : '${failure.message} ${error.message}',
        response: error.response,
      );
      throw failure;
    }

    final options = response.requestOptions;
    final status = response.statusCode;
    final text = response.data?.trim() ?? '';
    final data = _decode(text);
    if (status == null) {
      const failure = AnythinkResponseException(
        'Anythink returned no HTTP status.',
      );
      _logResponse(
        options,
        LogLevel.error,
        detail: failure.message,
        response: response,
      );
      throw failure;
    }
    if (status < 200 || status >= 300) {
      final failure = _httpError(status, data, text);
      _logResponse(options, LogLevel.error, response: response);
      throw failure;
    }

    final T result;
    try {
      result = readBody(data);
    } on AnythinkResponseException catch (failure) {
      _logResponse(
        options,
        LogLevel.error,
        response: response,
        detail: failure.message,
      );
      rethrow;
    }
    _logResponse(options, LogLevel.info, response: response);
    return result;
  }

  void logRetry(Response<dynamic> response) {
    if (!_logger.enabled) return;
    _logResponse(
      response.requestOptions,
      LogLevel.debug,
      response: response,
      detail: 'Preparing authenticated retry',
    );
  }

  void _logResponse(
    RequestOptions options,
    LogLevel level, {
    Response<dynamic>? response,
    String? detail,
    String? errorType,
  }) {
    final timer = _timers[options];
    if (timer == null) return;
    _timers[options] = null;
    timer.stop();

    _logHttp(
      'Response · ${options.method} · ${_logStatus(response)} · '
      '${timer.elapsedMilliseconds} ms',
      options.uri,
      level,
      headers: response?.headers.map,
      body: response?.data,
      contentType: response?.headers[Headers.contentTypeHeader]?.firstOrNull,
      detail: detail,
      errorType: errorType,
    );
  }

  void _logHttp(
    String title,
    Uri uri,
    LogLevel level, {
    Map<String, Object?>? headers,
    Object? body,
    String? contentType,
    String? detail,
    String? errorType,
  }) {
    final heading = '┌─ ${level.label} — $title\n│ $uri';
    try {
      final lines = [
        heading,
        if (errorType != null) '│ Network error: $errorType',
        if (detail != null) '│ Detail: ${detail.replaceAll('\n', '\n│ ')}',
        if (headers != null) ...[
          '├─ Headers',
          ..._logHeaders(headers),
          '├─ Body',
          '│ ${_logBody(body, contentType).replaceAll('\n', '\n│ ')}',
        ],
        '└─',
      ];
      _logger.log(LogComponent.http, level, lines.join('\n'));
    } catch (_) {
      _logger.log(
        LogComponent.http,
        level,
        '$heading\n│ Could not format HTTP diagnostics\n└─',
      );
    }
  }

  List<String> _logHeaders(Map<String, Object?> headers) => [
    if (headers.isEmpty) '│ (none)',
    for (final entry in headers.entries)
      if (entry.value case final Iterable<Object?> values
          when values.isNotEmpty)
        for (final value in values) '│ ${entry.key}: $value'
      else
        '│ ${entry.key}: ${entry.value}',
  ];

  String _logBody(Object? body, String? contentType) {
    if (body == null || body == '') return '(empty)';
    const encoder = JsonEncoder.withIndent('  ');
    if (body is! String) return encoder.convert(body);

    final mediaType = contentType?.split(';').first.trim().toLowerCase();
    final text = body.trimLeft();
    if (mediaType == 'application/json' ||
        (mediaType?.endsWith('+json') ?? false) ||
        text.startsWith('{') ||
        text.startsWith('[')) {
      try {
        return encoder.convert(jsonDecode(body));
      } on FormatException {
        // Keep malformed JSON and plain text visible as received.
      }
    }
    return body;
  }

  String _logStatus(Response<dynamic>? response) {
    final code = response?.statusCode;
    if (code == null) return response == null ? 'No response' : 'Unavailable';

    final reason = response?.statusMessage?.trim();
    final description = reason == null || reason.isEmpty
        ? switch (code) {
            200 => 'OK',
            201 => 'Created',
            204 => 'No Content',
            400 => 'Bad Request',
            401 => 'Unauthorized',
            403 => 'Forbidden',
            404 => 'Not Found',
            409 => 'Conflict',
            422 => 'Unprocessable Content',
            429 => 'Too Many Requests',
            500 => 'Internal Server Error',
            502 => 'Bad Gateway',
            503 => 'Service Unavailable',
            504 => 'Gateway Timeout',
            >= 100 && < 200 => 'Informational',
            >= 200 && < 300 => 'Success',
            >= 300 && < 400 => 'Redirection',
            >= 400 && < 500 => 'Client Error',
            >= 500 && < 600 => 'Server Error',
            _ => 'Unknown Status',
          }
        : reason;
    return '$code $description';
  }

  String _networkMessage(DioException error) => switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => 'The request to Anythink timed out.',
    DioExceptionType.badCertificate =>
      'The Anythink connection did not pass certificate validation.',
    _ => 'Could not connect to Anythink.',
  };

  Object? _decode(String text) {
    if (text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return text;
    }
  }

  AnythinkException _httpError(int status, Object? data, String text) {
    final problem = data is Map<String, Object?> ? data : null;
    final traceId =
        _nonEmptyString(problem?['traceId']) ??
        _nonEmptyString(problem?['trace_id']);
    final message =
        _responseMessage(data, text) ??
        switch (status) {
          401 => 'Anythink rejected the credentials or session.',
          _ => 'Anythink returned HTTP $status.',
        };

    if (status == 401) {
      return AnythinkAuthException(
        message,
        statusCode: status,
        traceId: traceId,
      );
    }
    if (status == 400) {
      final errors = problem?['errors'];
      return AnythinkValidationException(
        message,
        statusCode: status,
        traceId: traceId,
        fieldErrors: {
          if (errors is Map<String, Object?>)
            for (final entry in errors.entries)
              if (entry.value case final List<Object?> messages)
                entry.key: messages.whereType<String>().toList(),
        },
      );
    }
    final retryAfter = problem?['retry_after'];
    return AnythinkApiException(
      message,
      statusCode: status,
      traceId: traceId,
      retryAfter: retryAfter is int && retryAfter >= 0
          ? Duration(seconds: retryAfter)
          : null,
    );
  }

  String? _responseMessage(Object? data, String text) {
    if (data is Map<String, Object?>) {
      return _nonEmptyString(data['message']) ??
          _nonEmptyString(data['detail']) ??
          _nonEmptyString(data['title']) ??
          _nonEmptyString(data['error']);
    }
    return text.startsWith('<') ? null : _nonEmptyString(data);
  }

  String? _nonEmptyString(Object? value) =>
      value is String && value.trim().isNotEmpty ? value : null;
}
