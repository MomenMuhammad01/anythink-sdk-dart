import 'dart:developer' as developer;
import 'dart:math' show min;

enum LogComponent { core, auth, session, http, entities }

enum LogLevel {
  debug('DEBUG', 500),
  info('INFO', 800),
  warning('WARN', 900),
  error('ERROR', 1000);

  const LogLevel(this.label, this.value);

  final String label;
  final int value;
}

final class SdkLogger {
  const SdkLogger({this._write = developer.log});

  final void Function(
    String message, {
    required String name,
    required int level,
  })
  _write;

  bool get enabled =>
      !const bool.fromEnvironment('dart.vm.product') &&
      !const bool.fromEnvironment('dart.vm.profile');

  void log(LogComponent component, LogLevel level, String detail) {
    if (!enabled) return;
    try {
      final name = 'anythink.${component.name}';
      if (component == LogComponent.http) {
        // The Dart debug adapter indents every continuation of a log event.
        for (final line in detail.split('\n').expand(_wrapHttpLine)) {
          _write(line, name: name, level: level.value);
        }
      } else {
        _write('${level.label} — $detail', name: name, level: level.value);
      }
    } catch (_) {
      // SDK operations do not depend on the logging sink.
    }
  }

  Iterable<String> _wrapHttpLine(String line) sync* {
    const width = 72;
    if (line.length <= width) {
      yield line;
      return;
    }

    const continuation = '│ ↳ ';
    const step = width - continuation.length;
    final characters = line.runes.toList();
    yield String.fromCharCodes(characters, 0, min(width, characters.length));
    for (var start = width; start < characters.length; start += step) {
      final end = min(start + step, characters.length);
      yield '$continuation${String.fromCharCodes(characters, start, end)}';
    }
  }
}
