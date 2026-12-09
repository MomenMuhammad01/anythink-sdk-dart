import '../core/exceptions/anythink_exception.dart';
import '../core/logging/sdk_logger.dart';
import '../core/network/api_client.dart';

/// Read records from a project entity as the signed-in user.
final class EntityClient {
  EntityClient.internal(this._api, this._name, this._logger) {
    if (_name.trim().isEmpty ||
        _name == '.' ||
        _name == '..' ||
        _name.contains('/')) {
      throw ArgumentError.value(_name, 'name', 'Must be an entity API name.');
    }
  }

  final ApiClient _api;
  final String _name;
  final SdkLogger _logger;

  /// Reads one page using Anythink's default ordering.
  ///
  /// [page] starts at 1. [pageSize] accepts 1 through 1000.
  Future<EntityPage> list({int page = 1, int pageSize = 25}) async {
    if (page < 1) throw RangeError.range(page, 1, null, 'page');
    RangeError.checkValueInInterval(pageSize, 1, 1000, 'pageSize');

    _logger.log(
      LogComponent.entities,
      LogLevel.debug,
      'Fetching entity records',
    );
    final result = await _api.getEntityItems(_name, {
      'page': page,
      'pageSize': pageSize,
    }, _parsePage);
    final count = result.items.length;
    _logger.log(
      LogComponent.entities,
      LogLevel.info,
      'Retrieved $count ${count == 1 ? 'record' : 'records'}',
    );
    return result;
  }

  EntityPage _parsePage(Object? body) {
    if (body case {
      'items': final List<Object?> items,
      'has_next_page': final bool hasNextPage,
    }) {
      final records = <Map<String, Object?>>[];
      for (final item in items) {
        if (item is! Map<String, Object?>) {
          throw const AnythinkResponseException(
            'Anythink returned an entity record that is not a JSON object.',
          );
        }
        records.add(Map.unmodifiable(item));
      }
      return EntityPage._(List.unmodifiable(records), hasNextPage);
    }
    throw const AnythinkResponseException(
      'Anythink returned an invalid entity page.',
    );
  }
}

/// A page of records whose fields are determined by the project schema.
final class EntityPage {
  const EntityPage._(this.items, this.hasNextPage);

  /// The records in this page. Field names and values follow the entity schema.
  final List<Map<String, Object?>> items;

  /// Whether Anythink reports more records after this page.
  final bool hasNextPage;
}
