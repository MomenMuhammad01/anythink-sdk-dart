import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:anythink_sdk_example/auth/sign_in_screen.dart';
import 'package:anythink_sdk_example/auth/signed_in_screen.dart';
import 'package:anythink_sdk_example/entities/records_screen.dart';
import 'package:anythink_sdk_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('reports missing and invalid project configuration', (
    tester,
  ) async {
    for (final (value, message) in [
      ('', 'Set ANYTHINK_PROJECT_ID to run the example.'),
      ('invalid', 'ANYTHINK_PROJECT_ID must be a numeric project ID.'),
      ('0', 'Invalid ANYTHINK_PROJECT_ID. Must be positive.'),
    ]) {
      await tester.pumpWidget(buildExample(value));
      expect(find.text(message), findsOneWidget);
      expect(find.byType(SignInScreen), findsNothing);
    }
    await tester.pumpWidget(
      buildExample(
        '12345678',
        apiOriginValue: 'https://api.uk01-lon.anythink.cloud/org/12345678',
      ),
    );
    expect(
      find.text(
        'Invalid ANYTHINK_API_ORIGIN. apiOrigin must be an HTTPS origin.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the sign-in form opens with or without an explicit origin', (
    tester,
  ) async {
    for (final origin in ['', 'https://api.uk01-lon.anythink.cloud']) {
      await tester.pumpWidget(buildExample('12345678', apiOriginValue: origin));

      final screen = tester.widget<SignInScreen>(find.byType(SignInScreen));
      expect(screen.client.auth.session, isNull);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.byType(RecordsScreen), findsNothing);
    }
  });

  testWidgets('record browsing opens on demand and uses SDK validation', (
    tester,
  ) async {
    final client = AnythinkClient(config: AnythinkConfig(projectId: 12345678));
    await tester.pumpWidget(
      MaterialApp(
        home: SignedInScreen(client: client, onSessionEnded: (_, _) {}),
      ),
    );

    expect(find.text('Sign out'), findsOneWidget);
    expect(find.byType(RecordsScreen), findsNothing);
    await tester.tap(find.text('Browse records'));
    await tester.pumpAndSettle();

    final screen = tester.widget<RecordsScreen>(find.byType(RecordsScreen));
    expect(screen.client, same(client));
    expect(find.text('Entity API name'), findsOneWidget);
    expect(find.text('Load records'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'invalid/name');
    await tester.tap(find.text('Load records'));
    await tester.pumpAndSettle();

    expect(find.text('Must be an entity API name.'), findsOneWidget);
  });
}
