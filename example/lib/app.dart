import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:material_ui/material_ui.dart';

import 'auth/sign_in_screen.dart';
import 'auth/signed_in_screen.dart';

class ExampleApp extends StatelessWidget {
  ExampleApp({required AnythinkClient client, super.key})
    : _home = _signIn(client);

  ExampleApp.configurationError(String message, {super.key})
    : _home = _ConfigurationError(message);

  final Widget _home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Anythink SDK Example',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
    ),
    home: _home,
  );

  static Widget _signIn(AnythinkClient client, {String? message}) =>
      SignInScreen(
        client: client,
        message: message,
        onSignedIn: (context) => _showSignedIn(context, client),
      );

  static void _showSignedIn(BuildContext context, AnythinkClient client) {
    final screen = SignedInScreen(
      client: client,
      onSessionEnded: (context, message) =>
          _showSignIn(context, client, message),
    );
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  static void _showSignIn(
    BuildContext context,
    AnythinkClient client,
    String? message,
  ) {
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => _signIn(client, message: message),
      ),
    );
  }
}

class _ConfigurationError extends StatelessWidget {
  const _ConfigurationError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    ),
  );
}
