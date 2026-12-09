import 'dart:convert';

import 'package:material_ui/material_ui.dart';

class RecordTile extends StatelessWidget {
  const RecordTile({required this.record, super.key});

  final Map<String, Object?> record;

  @override
  Widget build(BuildContext context) {
    final label = record['__name'] ?? record['id'];
    return Card(
      child: ExpansionTile(
        title: Text(label?.toString() ?? 'Record'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              const JsonEncoder.withIndent('  ').convert(record),
            ),
          ),
        ],
      ),
    );
  }
}
