import 'package:anythink_sdk/anythink_sdk.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';

void main() {
  runApp(
    buildExample(
      const String.fromEnvironment('ANYTHINK_PROJECT_ID'),
      apiOriginValue: const String.fromEnvironment('ANYTHINK_API_ORIGIN'),
    ),
  );
}

Widget buildExample(String projectIdValue, {String apiOriginValue = ''}) {
  if (projectIdValue.trim().isEmpty) {
    return ExampleApp.configurationError(
      'Set ANYTHINK_PROJECT_ID to run the example.',
    );
  }

  final projectId = int.tryParse(projectIdValue);
  if (projectId == null) {
    return ExampleApp.configurationError(
      'ANYTHINK_PROJECT_ID must be a numeric project ID.',
    );
  }

  final origin = apiOriginValue.trim();
  final apiOrigin = origin.isEmpty ? null : Uri.tryParse(origin);
  if (origin.isNotEmpty && apiOrigin == null) {
    return ExampleApp.configurationError(
      'ANYTHINK_API_ORIGIN must be an HTTPS origin.',
    );
  }

  try {
    final client = AnythinkClient(
      config: AnythinkConfig(projectId: projectId, apiOrigin: apiOrigin),
    );
    return ExampleApp(client: client);
  } on ArgumentError catch (error) {
    final setting = error.name == 'projectId'
        ? 'ANYTHINK_PROJECT_ID'
        : 'ANYTHINK_API_ORIGIN';
    return ExampleApp.configurationError('Invalid $setting. ${error.message}');
  }
}
