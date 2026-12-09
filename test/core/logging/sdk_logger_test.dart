import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:anythink_sdk/src/core/logging/sdk_logger.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

import '../../helpers/mock_http_adapter.dart';

void main() {
  test(
    'development logs carry the HTTP exchange under the SDK namespace',
    () async {
      final exchanges = <String>[];
      final client = mockClient(
        (request) => switch (request.uri.path) {
          signInPath => tokenResponse(),
          notesPath => ResponseBody.fromString(
            '{"detail":"Permission denied"}',
            403,
            headers: {
              'x-request-id': ['fixture-id'],
            },
          ),
          _ => throw StateError('Unexpected request path.'),
        },
        logger: SdkLogger(
          write: (message, {required name, required level}) {
            if (name == 'anythink.http') exchanges.add(message);
          },
        ),
      );

      await signIn(client);
      await expectLater(
        client.entity('notes').list(page: 2),
        throwsA(isA<AnythinkApiException>()),
      );

      final output = exchanges.join('\n');
      for (final detail in [
        testPassword,
        'refresh-1',
        'Bearer access-1',
        'page=2',
        '403',
        'fixture-id',
        'Permission denied',
      ]) {
        expect(output, contains(detail));
      }
    },
  );
}
