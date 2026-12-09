# Anythink SDK for Dart & Flutter

![Experimental](https://img.shields.io/badge/status-experimental-F59E0B?style=flat-square)
![Dart 3.14+](https://img.shields.io/badge/Dart-3.14%2B-0175C2?style=flat-square&logo=dart&logoColor=white)
![Flutter 3.50+](https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter&logoColor=white)

An independent, experimental Dart SDK for integrating Flutter applications with [Anythink](https://anythink.cloud/). This proof of concept explores authentication, session management, and authenticated access to project data through a small public API.

The core is written in pure Dart using Dio. The project is under development, unofficial, and not intended for production use.

## Flutter platforms

![iOS](https://img.shields.io/badge/iOS-374151?style=flat-square&logo=apple&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?style=flat-square&logo=android&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-374151?style=flat-square&logo=apple&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-0078D4?style=flat-square)
![Linux](https://img.shields.io/badge/Linux-FCC624?style=flat-square&logo=linux&logoColor=black)
![Web](https://img.shields.io/badge/Web-4285F4?style=flat-square&logo=googlechrome&logoColor=white)

The same SDK API is designed for all six Flutter target platforms, without native plugins or platform-specific SDK code. The example currently includes iOS, Android, and web runners. The web build has been verified; native runtime compatibility has not yet been verified.

## Flutter example preview

<p align="center">
  <img src="docs/assets/example-flow.svg" alt="Illustrated sign-in, signed-in session, and entity records screens" width="760">
</p>

<p align="center"><em>Visual preview of the current experimental example flow.</em><br><sub>Illustration, not application screenshots.</sub></p>

## Features

- Email and password authentication and sign-out
- In-memory sessions, automatic token refresh, and a single shared refresh operation for concurrent reads
- Authenticated, paginated entity reads
- Typed SDK exceptions and request diagnostics
- Built-in development logging

## Getting started

### 1. Install

Add the Git dependency to your application's `pubspec.yaml`. The SDK requires Dart 3.14 or later in the Dart 3 series.

```yaml
dependencies:
  anythink_sdk:
    git:
      url: https://github.com/MomenMuhammad01/anythink-sdk-dart.git
      ref: main
```

Run `flutter pub get` (or `dart pub get` for a Dart-only project). Use a specific commit SHA instead of `main` for reproducible builds.

### 2. Configure your project

In [My Anythink](https://my.anythink.cloud/), locate your **Project / Org ID** and **API URL**. Use the HTTPS origin (scheme and host only) as `apiOrigin`.

Use an active project user with API Access enabled on their role. Grant that role Read permission on any entity you want to access.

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

Replace the sample values with your project's configuration. If omitted, the API origin defaults to `https://api.my.anythink.cloud`. Keep one client for the user's session.

### 4. Authenticate and access data

```dart
await anythink.auth.signIn(
  email: email,
  password: password,
);

// Optional: read a page of records.
final page = await anythink.entity('notes').list(
  page: 1,
  pageSize: 25,
);

for (final record in page.items) {
  print(record['id']);
}

// When the user signs out:
await anythink.auth.signOut();
```

Supply credentials collected by your application and replace `notes` with your entity's API name. Use `page.hasNextPage` for pagination. Authentication does not require an entity.

## Run the Flutter example

The [example app](example/) uses Flutter 3.50+, Material UI, and built-in state management. It demonstrates sign-in, optional entity browsing, and sign-out.

With an iOS simulator, Android emulator, or physical device connected, run the following from a local checkout:

```bash
cd example
flutter pub get
flutter run \
  --dart-define=ANYTHINK_PROJECT_ID=12345678 \
  --dart-define=ANYTHINK_API_ORIGIN=https://api.uk01-lon.anythink.cloud
```

Use your own project settings. Run `flutter devices` to find a device and add `-d <device-id>` if needed.

For web, add `-d chrome` to the same command. For a hosted web app, configure its origin in Anythink's Allowed Application URLs. Desktop runners are not bundled with this example.

## Architecture

```mermaid
flowchart TD
    App["Flutter application"] --> Client["AnythinkClient"]
    Client --> Auth["AuthClient"]
    Client --> Entity["EntityClient"]
    Auth --> Session["Session manager"]
    Session --> HTTP["Dio transport"]
    Entity --> HTTP
    HTTP --> API["Anythink REST API"]
```

The authentication interceptor attaches access tokens and replays an authenticated read at most once after an HTTP 401. Concurrent reads share a token refresh, and sign-out clears the local session before attempting server-side revocation.

The SDK does not impose any application architecture, state management library, or dependency injection framework.

## Error handling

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

Typed exceptions distinguish authentication, validation, network, HTTP, and unexpected-response failures. HTTP diagnostics include a trace or correlation ID when available.

## Development

From the repository root:

```bash
dart pub get
dart analyze lib test
dart test
```

For the example:

```bash
cd example
flutter pub get
flutter analyze
flutter test
```

Tests cover authentication, concurrent refresh, entity access, error handling, logging, and example widget behavior. Live verification has covered sign-in and authenticated reads; token refresh and server-side revocation have been tested with mocked responses.

Debug logs are emitted via `dart:developer` under the `anythink.*` namespaces and are disabled in profile and release builds. Debug logs include credentials and tokens; use disposable test accounts and do not share raw logs.

## Current scope

The experimental SDK is limited to email/password authentication, in-memory sessions, and read-only entity access. Persistent sessions, registration, social authentication, and entity writes are outside its current scope. It is not published on pub.dev.

[Anythink documentation](https://docs.anythink.cloud/) · [REST API reference](https://docs.anythink.cloud/reference/rest-api) · [Flutter example](example/)

---

Independently developed by [Mo'men Muhammad](https://github.com/MomenMuhammad01).
