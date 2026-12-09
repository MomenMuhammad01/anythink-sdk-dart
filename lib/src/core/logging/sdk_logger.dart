import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math' show min;

import 'package:dio/dio.dart';

enum LogComponent { core, auth, session, http, entities }

enum LogLevel {
  debug('DEBUG', 500),
  info('INFO', 800),
  warning('WARN', 900),
  error('ERROR', 1000);

  const LogLevel(this.label, this.value);

  final String label;
  final int value;
}

final class SdkLogger {
  const SdkLogger({this._write = developer.log});

  final void Function(
    String message, {
    required String name,
    required int level,
  })
  _write;

  bool get enabled =>
      !const bool.fromEnvironment('dart.vm.product') &&
      !const bool.fromEnvironment('dart.vm.profile');

  void log(LogComponent component, LogLevel level, String detail) {
    if (!enabled) return;
    try {
      final name = 'anythink.${component.name}';
      if (component == LogComponent.http) {
        // The Dart debug adapter indents every continuation of a log event.
        for (final line in detail.split('\n').expand(_wrapHttpLine)) {
          _write(line, name: name, level: level.value);
        }
      } else {
        _write('${level.label} — $detail', name: name, level: level.value);
      }
    } catch (_) {
      // SDK operations do not depend on the logging sink.
    }
  }

  void logRequest(RequestOptions options) => _logHttp(
    'Request · ${options.method}',
    options.uri,
    LogLevel.info,
    headers: options.headers,
    body: options.data,
    contentType: options.contentType,
  );

  void logResponse(
    RequestOptions options,
    LogLevel level,
    int elapsedMilliseconds, {
    Response<dynamic>? response,
    String? detail,
    String? errorType,
  }) => _logHttp(
    'Response · ${options.method} · ${_logStatus(response)} · '
    '$elapsedMilliseconds ms',
    options.uri,
    level,
    headers: response?.headers.map,
    body: response?.data,
    contentType: response?.headers[Headers.contentTypeHeader]?.firstOrNull,
    detail: detail,
    errorType: errorType,
  );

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
      log(LogComponent.http, level, lines.join('\n'));
    } catch (_) {
      log(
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

  Iterable<String> _wrapHttpLine(String line) sync* {
    const width = 72;
    if (line.length <= width) {
      yield line;
      return;
    }

    const continuation = '│ ↳ ';
    const step = width - continuation.length;
    final characters = line.runes.toList();
    yield String.fromCharCodes(characters, 0, min(width, characters.length));
    for (var start = width; start < characters.length; start += step) {
      final end = min(start + step, characters.length);
      yield '$continuation${String.fromCharCodes(characters, start, end)}';
    }
  }
}
