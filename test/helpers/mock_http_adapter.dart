import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:anythink_sdk/src/anythink_client.dart';
import 'package:anythink_sdk/src/core/logging/sdk_logger.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

const projectPath = '/org/12345678';
const signInPath = '$projectPath/auth/v1/token';
const refreshPath = '$projectPath/auth/v1/refresh';
const signOutPath = '$projectPath/auth/v1/logout';
const notesPath = '$projectPath/entities/notes/items';

const testEmail = 'reader@example.test';
const testPassword = 'mock-password';

AnythinkClient mockClient(
  FutureOr<ResponseBody> Function(RequestOptions) respond, {
  SdkLogger logger = const SdkLogger(),
}) {
  final dio = Dio()..httpClientAdapter = _MockHttpAdapter(respond);
  addTearDown(dio.close);
  return createAnythinkClient(
    AnythinkConfig(projectId: 12345678),
    dio,
    logger: logger,
  );
}

Future<AnythinkSession> signIn(AnythinkClient client) =>
    client.auth.signIn(email: testEmail, password: testPassword);

ResponseBody tokenResponse({
  String access = 'access-1',
  String refresh = 'refresh-1',
}) => jsonResponse(200, {
  'access_token': access,
  'refresh_token': refresh,
  'expires_in': 1800,
});

ResponseBody jsonResponse(int status, Map<String, Object?> data) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

final class _MockHttpAdapter implements HttpClientAdapter {
  _MockHttpAdapter(this._respond);

  final FutureOr<ResponseBody> Function(RequestOptions) _respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    return _respond(options);
  }

  @override
  void close({bool force = false}) {}
}
