import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

import '../helpers/mock_http_adapter.dart';

void main() {
  test('failed sign-in preserves API details and leaves no session', () async {
    final responses = [
      jsonResponse(400, {
        'title': 'Validation failed',
        'traceId': 'example-trace',
        'errors': {
          'Email': ['Enter a valid email address.'],
        },
      }),
      jsonResponse(200, {'access_token': 'access-1', 'expires_in': 1800}),
    ];
    final client = mockClient((request) {
      expect(request.uri.path, signInPath);
      return responses.removeAt(0);
    });

    await expectLater(
      signIn(client),
      throwsA(
        isA<AnythinkValidationException>()
            .having((error) => error.statusCode, 'status', 400)
            .having((error) => error.traceId, 'trace ID', 'example-trace')
            .having((error) => error.fieldErrors, 'field errors', {
              'Email': ['Enter a valid email address.'],
            }),
      ),
    );
    expect(client.auth.session, isNull);

    await expectLater(
      signIn(client),
      throwsA(isA<AnythinkResponseException>()),
    );
    expect(client.auth.session, isNull);
  });

  test(
    'prefers the body trace ID and falls back to the correlation ID',
    () async {
      final responses = ['{"trace_id":"body-trace"}', '{"traceId":" "}'];
      final client = mockClient(
        (_) => ResponseBody.fromString(
          responses.removeAt(0),
          401,
          headers: {
            'X-Correlation-ID': ['header-correlation'],
          },
        ),
      );

      for (final expected in ['body-trace', 'header-correlation']) {
        await expectLater(
          signIn(client),
          throwsA(
            isA<AnythinkAuthException>().having(
              (error) => error.traceId,
              'trace ID',
              expected,
            ),
          ),
        );
      }
    },
  );
}
