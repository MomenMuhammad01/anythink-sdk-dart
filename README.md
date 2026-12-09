# Anythink SDK for Dart & Flutter

![Status: Experimental](https://img.shields.io/badge/status-experimental-F59E0B?style=flat-square)
![Dart 3.14+](https://img.shields.io/badge/Dart-3.14%2B-0175C2?style=flat-square&logo=dart&logoColor=white)
![Flutter 3.50+](https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter&logoColor=white)
![Cross-platform](https://img.shields.io/badge/platform-cross--platform-374151?style=flat-square)

A lightweight, cross-platform Dart SDK for integrating Dart and Flutter applications with the [Anythink](https://anythink.cloud/) platform.

Built around a small, predictable API, the SDK handles authentication, session management, and access to project data while keeping networking details out of application code. Its core is written in pure Dart, independent of Flutter and application-level state management.

> [!NOTE]
> This is an independent, unofficial, experimental SDK under active development. It is intended for evaluation and integration exploration, not production use. Its API and scope may evolve.

## Platforms

![iOS](https://img.shields.io/badge/iOS-374151?style=flat-square&logo=apple&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?style=flat-square&logo=android&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-374151?style=flat-square&logo=apple&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-0078D4?style=flat-square)
![Linux](https://img.shields.io/badge/Linux-FCC624?style=flat-square&logo=linux&logoColor=black)
![Web](https://img.shields.io/badge/Web-4285F4?style=flat-square&logo=googlechrome&logoColor=white)

The SDK targets **iOS, Android, macOS, Windows, Linux, and Web** through a shared pure Dart implementation. It communicates with the Anythink REST API using Dio, with no native plugins or platform-specific SDK code. The same public API is available to Dart and Flutter applications across these targets.

The bundled Flutter example is mobile-first and currently includes iOS, Android, and web runners. The web build has been verified; runtime validation across all target platforms is ongoing.

## Features

| Capability | Description |
| --- | --- |
| Authentication | Email and password sign-in and sign-out |
| Session management | In-memory sessions and automatic access-token refresh on authenticated reads |
| Token rotation | Concurrent requests share a single refresh operation, with a bounded retry |
| Entity access | Authenticated, paginated reads from project-defined entities |
| Error handling | Typed exceptions with HTTP status, validation details, and request diagnostics |
| Developer tooling | Built-in debug logging and a Flutter integration example |

## Getting started

### 1. Install the SDK

The package requires Dart 3.14 or later in the Dart 3 series. Add the Git dependency directly to your application's `pubspec.yaml`:

```yaml
dependencies:
  anythink_sdk:
    git:
      url: https://github.com/MomenMuhammad01/anythink-sdk-dart.git
      ref: main
```

Run `flutter pub get` (or `dart pub get` for a Dart-only project). No manual clone is required. While the repository is private, Git must be authenticated with an account that has access. For reproducible builds, replace `main` with a specific commit SHA.

### 2. Configure your Anythink project

In [My Anythink](https://my.anythink.cloud/), open your project and locate its **Project / Org ID** and **API URL**.

- Use the API URL's HTTPS origin (scheme and host only) as `apiOrigin`. The SDK constructs the project and endpoint paths.
- Use an active project user with API Access enabled on their role.
- For entity reads, grant that role Read permission on the desired entity.

See the [project API documentation](https://docs.anythink.cloud/guides/rest-api/project-api-docs) for more information.

### 3. Initialize the client

```dart
import 'package:anythink_sdk/anythink_sdk.dart';

final anythink = AnythinkClient(
  config: AnythinkConfig(
    projectId: 12345678,
    apiOrigin: Uri.https('api.uk01-lon.anythink.cloud'),
  ),
);
```

Replace the example project ID and origin with your project's values. If no origin is provided, the SDK uses `https://api.my.anythink.cloud`.

Keep a single client for the user's session and inject it wherever your application needs it.

### 4. Authenticate and access data

```dart
await anythink.auth.signIn(
  email: email,
  password: password,
);

final page = await anythink.entity('notes').list(
  page: 1,
  pageSize: 25,
);

for (final record in page.items) {
  print(record['id']);
}

// Use page.hasNextPage to determine whether more records are available.

// When the user signs out:
await anythink.auth.signOut();
```

Supply credentials collected by your application and replace `notes` with your entity's API name. Entity access is optional and independent of authentication.

## Flutter example

The [example application](example/) demonstrates a mobile-first integration using the SDK, Material UI, and Flutter's built-in state management. It covers three simple flows:

```mermaid
flowchart LR
    A["Initialize client"] --> B["Sign in"]
    B --> C["Signed-in session"]
    C --> D["Browse records"]
    D --> C
    C --> E["Sign out"]
    E --> B
```

### Run on iOS or Android

Use Flutter 3.50 or later. Start an iOS simulator, an Android emulator, or connect a physical device with the required Flutter platform tooling configured.

From the repository root:

```bash
cd example
flutter pub get
flutter devices
flutter run \
  --dart-define=ANYTHINK_PROJECT_ID=12345678 \
  --dart-define=ANYTHINK_API_ORIGIN=https://api.uk01-lon.anythink.cloud
```

Select your mobile device when prompted, or add `-d <device-id>` to target it explicitly. Replace the configuration values with your own project settings.

Sign in with a project user, optionally browse an entity's records, and sign out.

### Additional platforms

The SDK can also be integrated into Flutter desktop applications on macOS, Windows, and Linux using the same installation and initialization steps. Desktop runners are not currently bundled with the example.

To run the example on web, use `flutter run -d chrome` with the same project configuration above. For hosted web applications, configure the application's origin in Anythink's Allowed Application URLs.

## How it works

```mermaid
flowchart TD
    App["Dart / Flutter application"] --> Client["AnythinkClient"]
    Client --> Auth["AuthClient"]
    Client --> Entity["EntityClient"]
    Auth --> Session["Session manager"]
    Session --> HTTP["Dio transport"]
    Entity --> HTTP
    HTTP --> API["Anythink REST API"]
```

The public client is the entry point for all operations. Internally, authentication and entity access share a Dio-based transport. Session management coordinates token rotation, while an authentication interceptor attaches access tokens and retries an authenticated read at most once after an HTTP 401.

The SDK does not impose a state management library, dependency injection framework, or application architecture.

## Handling errors

SDK failures expose a consistent exception hierarchy.

```dart
try {
  final page = await anythink.entity('notes').list();
  print(page.items.length);
} on AnythinkException catch (error) {
  print(error.message);
  print(error.statusCode);
  print(error.traceId);
}
```

| Exception | Purpose |
| --- | --- |
| `AnythinkAuthException` | Authentication or session failures |
| `AnythinkValidationException` | Request validation, including field errors when provided |
| `AnythinkNetworkException` | Connection, TLS, and timeout failures |
| `AnythinkApiException` | Other unsuccessful HTTP responses |
| `AnythinkResponseException` | Unexpected successful response payloads |

HTTP diagnostics include the response trace ID or correlation ID when available. Invalid local arguments raise standard Dart argument errors.

## Development

Run the SDK checks from the repository root:

```bash
dart pub get
dart analyze lib test
dart test
```

Run the example checks:

```bash
cd example
flutter pub get
flutter analyze
flutter test
```

The test suite covers authentication, concurrent token refresh, authenticated reads, exception mapping, development logging, and example widget behavior. Live integration has covered sign-in and authenticated entity reads; token refresh and server-side revocation have been exercised with mocked HTTP responses.

Development logs are emitted through `dart:developer` under the `anythink.*` namespaces and are disabled in profile and release builds. Debug logs include full HTTP traffic, including credentials and tokens. Use disposable test accounts and do not share raw logs.

## Project status

The current experimental implementation focuses on email/password authentication, in-memory sessions, and read-only entity access. Persistent sessions, registration, social authentication, and entity writes are outside the current scope.

The package is not published to pub.dev.

## Resources

- [Anythink documentation](https://docs.anythink.cloud/)
- [REST API reference](https://docs.anythink.cloud/reference/rest-api)
- [Authentication and sessions](https://docs.anythink.cloud/guides/authentication/sign-in)
- [Flutter example](example/)

---

Independently developed by [Mo'men Muhammad](https://github.com/MomenMuhammad01). This project is not an official Anythink SDK.
