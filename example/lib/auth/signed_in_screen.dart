import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:material_ui/material_ui.dart';

import '../entities/records_screen.dart';

class SignedInScreen extends StatefulWidget {
  const SignedInScreen({
    required this.client,
    required this.onSessionEnded,
    super.key,
  });

  final AnythinkClient client;
  final void Function(BuildContext context, String? message) onSessionEnded;

  @override
  State<SignedInScreen> createState() => _SignedInScreenState();
}

class _SignedInScreenState extends State<SignedInScreen> {
  bool _busy = false;

  Future<void> _browseRecords() async {
    if (_busy) return;
    setState(() => _busy = true);
    final message = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => RecordsScreen(client: widget.client),
      ),
    );
    if (!mounted) return;
    if (widget.client.auth.session == null) {
      widget.onSessionEnded(context, message);
      return;
    }
    setState(() => _busy = false);
  }

  Future<void> _signOut() async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      await widget.client.auth.signOut();
    } on AnythinkException catch (error) {
      message =
          'Signed out on this device. Server sign-out failed. ${error.message}';
    }
    if (mounted) widget.onSessionEnded(context, message);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Signed in'),
      actions: [
        TextButton(
          onPressed: _busy ? null : _signOut,
          child: const Text('Sign out'),
        ),
      ],
    ),
    body: Center(
      child: FilledButton(
        onPressed: _busy ? null : _browseRecords,
        child: const Text('Browse records'),
      ),
    ),
  );
}
