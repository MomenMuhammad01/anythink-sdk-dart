import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:material_ui/material_ui.dart';

import 'record_tile.dart';

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({required this.client, super.key});

  final AnythinkClient client;

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  final _entityName = TextEditingController();
  bool _loading = false;
  String? _error;
  List<Map<String, Object?>>? _records;

  @override
  void dispose() {
    _entityName.dispose();
    super.dispose();
  }

  Future<void> _readRecords() async {
    if (_loading) return;
    final name = _entityName.text.trim();
    setState(() {
      _loading = true;
      _error = null;
      _records = null;
    });

    try {
      final page = await widget.client.entity(name).list();
      if (mounted) setState(() => _records = page.items);
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } on AnythinkException catch (error) {
      if (!mounted) return;
      if (widget.client.auth.session == null) {
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop(error.message);
        }
        return;
      }
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    return Scaffold(
      appBar: AppBar(title: const Text('Entity records')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _entityName,
                  enabled: !_loading,
                  decoration: const InputDecoration(
                    labelText: 'Entity API name',
                    hintText: 'notes',
                  ),
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _readRecords(),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed: _loading ? null : _readRecords,
                    child: Text(_loading ? 'Loading…' : 'Load records'),
                  ),
                ),
                if (_loading) const LinearProgressIndicator(),
                if (_error case final String error) ...[
                  const SizedBox(height: 16),
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (records != null) ...[
                  const SizedBox(height: 16),
                  if (records.isEmpty) const Text('No records to display.'),
                  for (final record in records) RecordTile(record: record),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
