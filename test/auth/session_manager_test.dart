import 'dart:async';

import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

import '../helpers/mock_http_adapter.dart';

void main() {
  test(
    'overlapping reads share one refresh even when a 401 arrives late',
    () async {
      final allReadsSent = Completer<void>();
      final releaseLateRead = Completer<void>();
      var oldReads = 0;
      var replays = 0;
      var refreshes = 0;
      final client = mockClient((request) async {
        switch (request.uri.path) {
          case signInPath:
            return tokenResponse();
          case refreshPath:
            refreshes++;
            expect(request.data, {'token': 'refresh-1'});
            return tokenResponse(access: 'access-2', refresh: 'refresh-2');
          case notesPath:
            if (request.headers['Authorization'] == 'Bearer access-2') {
              replays++;
              return jsonResponse(200, {'items': [], 'has_next_page': false});
            }
            expect(request.headers['Authorization'], 'Bearer access-1');
            if (++oldReads == 3) allReadsSent.complete();
            await allReadsSent.future;
            if (request.uri.queryParameters['page'] == '3') {
              await releaseLateRead.future;
            }
            return ResponseBody.fromString('Unauthorized', 401);
          default:
            throw StateError('Unexpected request path.');
        }
      });

      final initial = await signIn(client);
      final entity = client.entity('notes');
      final first = entity.list();
      final second = entity.list(page: 2);
      final late = entity.list(page: 3);
      await Future.wait([first, second]);
      releaseLateRead.complete();
      await late;

      expect(refreshes, 1);
      expect(replays, 3);
      expect(client.auth.session, isNot(same(initial)));
    },
  );

  test('a read that fails again is replayed only once', () async {
    var reads = 0;
    var refreshes = 0;
    final client = mockClient((request) {
      switch (request.uri.path) {
        case signInPath:
          return tokenResponse();
        case refreshPath:
          refreshes++;
          return tokenResponse(access: 'access-2', refresh: 'refresh-2');
        case notesPath:
          expect(request.uri.queryParameters, {'page': '3', 'pageSize': '10'});
          reads++;
          return ResponseBody.fromString('Unauthorized', 401);
        default:
          throw StateError('Unexpected request path.');
      }
    });

    await signIn(client);
    await expectLater(
      client.entity('notes').list(page: 3, pageSize: 10),
      throwsA(isA<AnythinkAuthException>()),
    );
    expect(reads, 2);
    expect(refreshes, 1);
  });

  test(
    'a refresh timeout preserves the session but a rejection clears it',
    () async {
      var refreshes = 0;
      final client = mockClient((request) {
        switch (request.uri.path) {
          case signInPath:
            return tokenResponse();
          case refreshPath:
            if (++refreshes == 1) {
              throw DioException(
                requestOptions: request,
                type: DioExceptionType.receiveTimeout,
              );
            }
            return ResponseBody.fromString('Invalid refresh token', 401);
          case notesPath:
            return ResponseBody.fromString('Unauthorized', 401);
          default:
            throw StateError('Unexpected request path.');
        }
      });

      final initial = await signIn(client);
      final entity = client.entity('notes');
      await expectLater(
        entity.list(),
        throwsA(isA<AnythinkNetworkException>()),
      );
      expect(client.auth.session, same(initial));

      await expectLater(entity.list(), throwsA(isA<AnythinkAuthException>()));
      expect(client.auth.session, isNull);
      await expectLater(entity.list(), throwsA(isA<AnythinkAuthException>()));
      expect(refreshes, 2);
    },
  );

  test(
    'sign-out clears the session and revokes an in-flight rotated token',
    () async {
      final refreshStarted = Completer<void>();
      final finishRefresh = Completer<void>();
      final client = mockClient((request) async {
        switch (request.uri.path) {
          case signInPath:
            return tokenResponse();
          case refreshPath:
            refreshStarted.complete();
            await finishRefresh.future;
            return tokenResponse(access: 'access-2', refresh: 'refresh-2');
          case notesPath:
            expect(request.headers['Authorization'], 'Bearer access-1');
            return ResponseBody.fromString('Unauthorized', 401);
          case signOutPath:
            expect(request.data, {'token': 'refresh-2'});
            return ResponseBody.fromString('', 200);
          default:
            throw StateError('Unexpected request path.');
        }
      });

      await signIn(client);
      final read = expectLater(
        client.entity('notes').list(),
        throwsA(isA<AnythinkAuthException>()),
      );
      await refreshStarted.future;
      final signOut = client.auth.signOut();
      expect(client.auth.session, isNull);

      finishRefresh.complete();
      await Future.wait([signOut, read]);
      expect(client.auth.session, isNull);
    },
  );

  test('a late sign-in cannot restore the session after sign-out', () async {
    final requestStarted = Completer<void>();
    final finishSignIn = Completer<ResponseBody>();
    final client = mockClient((_) {
      requestStarted.complete();
      return finishSignIn.future;
    });

    final signedIn = expectLater(
      signIn(client),
      throwsA(isA<AnythinkAuthException>()),
    );
    await requestStarted.future;
    await client.auth.signOut();
    finishSignIn.complete(tokenResponse());
    await signedIn;
    expect(client.auth.session, isNull);
  });
}
