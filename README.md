# Anythink SDK for Dart

`anythink_sdk` is an unofficial, independently developed Dart client for
Anythink. It covers email and password sign-in, in-memory sessions with
automatic token rotation, sign-out, and paginated entity reads as a project
user.

## Installation and configuration

Use Dart 3.14 or later in the Dart 3 series. Add this checkout as a path
dependency in your application's `pubspec.yaml`, then run `dart pub get`
or `flutter pub get` from the application directory.

```yaml
dependencies:
  anythink_sdk:
    path: ../anythink_sdk
```

In **My Anythink → Projects**, select your project and copy its **Project /
Org ID** and **API URL**. You can also open **API Docs** in the project
dashboard and use the origin from the sign-in request URL shown in Swagger.
Pass the scheme and host, such as `https://api.uk01-lon.anythink.cloud`, as
`AnythinkConfig.apiOrigin`. The SDK adds `/org/<project ID>` and the endpoint
path. The default origin is `https://api.my.anythink.cloud`. [Project settings](https://docs.anythink.cloud/deploy/account-and-billing#open-a-project-in-the-anythink-dashboard) · [Project API docs](https://docs.anythink.cloud/guides/rest-api/project-api-docs)

Use an active project user. To read an entity, enable **API Access** for
the user's role and grant the role **Read** permission on that entity.

## Quick start

Call this function with credentials collected by your app and the API name
of an entity in your project.

```dart
import 'package:anythink_sdk/anythink_sdk.dart';

Future<void> readRecords({
  required int projectId,
  required Uri apiOrigin,
  required String entityName,
  required String email,
  required String password,
}) async {
  final client = AnythinkClient(
    config: AnythinkConfig(projectId: projectId, apiOrigin: apiOrigin),
  );

  await client.auth.signIn(email: email, password: password);
  try {
    final page = await client.entity(entityName).list(page: 1, pageSize: 25);
    print('Read ${page.items.length} records.');
    print('More pages: ${page.hasNextPage}');
  } finally {
    await client.auth.signOut();
  }
}
```

## Authentication and sessions

In an interactive app, create one client per signed-in user and keep it
for subsequent reads. `client.auth.session` returns a snapshot with an
estimated access-token expiry, or `null` when the client has no session.

A read that receives `401` can trigger a refresh and is replayed at most once.
Concurrent reads share a refresh, and the SDK replaces the token pair after
rotation. A connection failure during refresh leaves the session available
for a later attempt. A rejected refresh token clears the session.
`signOut()` clears the local session immediately, then attempts to revoke
the current refresh token. The returned future can fail if revocation fails.
[Anythink session lifecycle](https://docs.anythink.cloud/guides/authentication/sign-in#sessions-access-and-refresh-tokens)

## Entity reads

`client.entity(name).list()` reads one page using Anythink's default
ordering. Pages start at 1 and default to 25 records. Set `pageSize` to a
value from 1 to 1,000. Each item is a map whose fields follow the project
schema. Use `hasNextPage` to decide whether to request the next page.
Anythink applies the signed-in user's permissions and row-level access.
[Anythink REST reference](https://docs.anythink.cloud/reference/rest-api#list-records)

## Error handling

Catch `AnythinkException` to handle SDK failures. Use `message` for feedback
and `statusCode` or `traceId` for diagnostics when present.

| Exception | When to expect it |
| --- | --- |
| `AnythinkAuthException` | The session is absent or changed, or Anythink returned `401`. |
| `AnythinkValidationException` | Anythink returned `400`. Check `fieldErrors` for messages grouped by field. |
| `AnythinkNetworkException` | A connection or certificate check failed, or the request timed out. |
| `AnythinkApiException` | Another HTTP error, such as a role denial or rate limit. Check `retryAfter` when present. |
| `AnythinkResponseException` | A successful response had an unexpected shape. |

Invalid local arguments, such as a page number below 1, produce Dart
argument errors.

## SDK logging

The SDK logs automatically in debug builds through `dart:developer`.
Use the `anythink.*` logger names to find HTTP, authentication, session,
and entity activity. Profile and release builds stay silent.

HTTP logs show a request block before dispatch and a response block on
completion. Both include the method, full URL, headers, and body. The
response adds the status and duration. JSON bodies are indented, and `↳`
marks where a long line continues. Debug logs include the full traffic,
including credentials and application data.

```text
[anythink.http] ┌─ INFO — Request · GET
[anythink.http] │ https://api.my.anythink.cloud/org/12345678/entities/notes/items
[anythink.http] ├─ Headers
[anythink.http] │ Authorization: Bearer example-token
[anythink.http] ├─ Body
[anythink.http] │ (empty)
[anythink.http] └─

[anythink.http] ┌─ INFO — Response · GET · 200 OK · 116 ms
[anythink.http] │ https://api.my.anythink.cloud/org/12345678/entities/notes/items
[anythink.http] ├─ Headers
[anythink.http] │ content-type: application/json
[anythink.http] ├─ Body
[anythink.http] │ {
[anythink.http] │   "items": [],
[anythink.http] │   "has_next_page": false
[anythink.http] │ }
[anythink.http] └─
```

## Architecture

`AnythinkClient` owns the project configuration and session. Auth and entity
operations share a small Dio transport that maps HTTP failures to SDK
exceptions. Routes declare whether they need a signed-in session. An
internal Dio interceptor attaches bearer tokens and can replay an
authenticated read once after a `401`. The session manager coordinates
token rotation. The Flutter example creates one client from the project ID
and optional API origin, then passes it to the sign-in and records screens.

## Flutter example

Use Flutter 3.50 or later with Chrome installed. From the checkout, run:

```sh
cd example
flutter pub get
flutter run -d chrome \
  --dart-define=ANYTHINK_PROJECT_ID=12345678 \
  --dart-define=ANYTHINK_API_ORIGIN=https://api.uk01-lon.anythink.cloud
```

Replace the project ID and origin with the values from your project's
dashboard. You can omit `ANYTHINK_API_ORIGIN` when your project uses the
default origin. Enter a project user's credentials in the app. You can
sign out from the signed-in screen. To read records, choose
**Browse records**, enter an entity API name such as `notes`, and select
**Load records**. The example shows the first page your user can access.
In a Flutter web debug run, SDK events appear at the browser console's
verbose level.
For a hosted web app, add its origin to **Allowed Application URLs** in the
Anythink dashboard. [Anythink web application setup](https://docs.anythink.cloud/guides/rest-api/sdk#set-up-your-project)

## Testing and limitations

From the checkout root:

```sh
dart pub get
dart format --output=none --set-exit-if-changed lib test example/lib example/test
dart analyze
dart test
```

The test suite passes with mocked HTTP responses for sign-in, authenticated
reads, error handling, concurrent refresh, sign-out, and SDK logging. The
Flutter example has widget tests for startup configuration and optional
record browsing. From `example/`, run `flutter analyze` and `flutter test`.
Pass the same `--dart-define` values when building with `flutter build web`.
Live verification covered sign-in, rejection of invalid credentials, and
authenticated entity reads. Token refresh and server-side revocation were
verified with mocked responses.

Each client holds a single session in memory. Closing the app ends the
local session. The current SDK covers email and password sign-in and
read-only entity listing. Registration, social sign-in, persistent sessions,
and entity writes are outside this scope.
