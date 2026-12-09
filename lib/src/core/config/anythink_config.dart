/// Connection settings for an Anythink project.
final class AnythinkConfig {
  AnythinkConfig({required this.projectId, Uri? apiOrigin})
    : apiOrigin = apiOrigin ?? Uri.https('api.my.anythink.cloud') {
    if (projectId <= 0) {
      throw ArgumentError.value(projectId, 'projectId', 'Must be positive.');
    }

    final origin = this.apiOrigin;
    if (origin.scheme != 'https' ||
        origin.host.isEmpty ||
        origin.userInfo.isNotEmpty ||
        (origin.path.isNotEmpty && origin.path != '/') ||
        origin.hasQuery ||
        origin.hasFragment) {
      throw ArgumentError('apiOrigin must be an HTTPS origin.');
    }
  }

  /// The numeric project ID shown after `/org/` in the dashboard URL.
  final int projectId;

  /// The HTTPS API origin. Defaults to `https://api.my.anythink.cloud`.
  final Uri apiOrigin;
}
