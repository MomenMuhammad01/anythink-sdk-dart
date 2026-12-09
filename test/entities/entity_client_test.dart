import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

import '../helpers/mock_http_adapter.dart';

void main() {
  test(
    'signs in, reads authenticated records, and surfaces access denial',
    () async {
      var reads = 0;
      final client = mockClient((request) {
        switch (request.uri.path) {
          case signInPath:
            expect(request.method, 'POST');
            expect(request.data, {
              'email': testEmail,
              'password': testPassword,
            });
            return tokenResponse();
          case notesPath:
            expect(request.headers['Authorization'], 'Bearer access-1');
            if (++reads == 2) return ResponseBody.fromString('Forbidden', 403);
            expect(request.uri.queryParameters, {'page': '2', 'pageSize': '5'});
            return jsonResponse(200, {
              'items': [
                {'id': 7, 'title': 'First note'},
              ],
              'has_next_page': true,
            });
          default:
            throw StateError('Unexpected request path.');
        }
      });

      final session = await signIn(client);
      expect(client.auth.session, same(session));
      final entity = client.entity('notes');
      final page = await entity.list(page: 2, pageSize: 5);
      expect(page.items.single, {'id': 7, 'title': 'First note'});
      expect(page.hasNextPage, isTrue);

      await expectLater(
        entity.list(),
        throwsA(
          isA<AnythinkApiException>()
              .having((error) => error.statusCode, 'status', 403)
              .having((error) => error.message, 'message', 'Forbidden'),
        ),
      );
      expect(client.auth.session, same(session));
    },
  );
}
