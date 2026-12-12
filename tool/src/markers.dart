/// Marker-line handling for the init tool. Pure string functions, `dart:` only.
library;

/// Thrown when BEGIN/END markers are unbalanced.
class MarkerException implements Exception {
  MarkerException(this.message);

  final String message;

  @override
  String toString() => 'MarkerException: $message';
}

final RegExp _markerLine = RegExp(
  r'^\s*(?://|#|<!--)\s*(BEGIN|END)_([A-Z][A-Z0-9_]*)\s*(?:-->)?\s*$',
);

/// Adds [line] to [kept], unless it is blank, the last kept line is blank and
/// lines were removed between the two: removal must not leave a double blank
/// line that `dart format` would rewrite.
void _keep(List<String> kept, String line, {required bool afterRemoval}) {
  if (afterRemoval &&
      line.trim().isEmpty &&
      kept.isNotEmpty &&
      kept.last.trim().isEmpty) {
    return;
  }
  kept.add(line);
}

/// Removes each `BEGIN_<marker>` ... `END_<marker>` block, marker lines included.
String stripBlocks(String text, String marker) {
  final kept = <String>[];
  var removed = false;
  var open = false;
  var openLine = 0;
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final match = _markerLine.firstMatch(lines[i]);
    if (match != null && match.group(2) == marker) {
      final isBegin = match.group(1) == 'BEGIN';
      if (isBegin) {
        if (open) {
          throw MarkerException(
            'Nested BEGIN_$marker at line ${i + 1} '
            '(already open since line $openLine)',
          );
        }
        open = true;
        openLine = i + 1;
      } else {
        if (!open) {
          throw MarkerException(
            'END_$marker without BEGIN_$marker at line ${i + 1}',
          );
        }
        open = false;
      }
      removed = true;
      continue;
    }
    if (open) {
      removed = true;
    } else {
      _keep(kept, lines[i], afterRemoval: removed);
      removed = false;
    }
  }
  if (open) {
    throw MarkerException('Unclosed BEGIN_$marker at line $openLine');
  }
  return kept.join('\n');
}

/// Removes every marker line of any name, keeping the content between them.
String stripMarkerLines(String text) {
  final kept = <String>[];
  var removed = false;
  for (final line in text.split('\n')) {
    if (_markerLine.hasMatch(line)) {
      removed = true;
    } else {
      _keep(kept, line, afterRemoval: removed);
      removed = false;
    }
  }
  return kept.join('\n');
}

/// Whether [text] contains at least one marker line.
bool hasMarkerLines(String text) => text.split('\n').any(_markerLine.hasMatch);

/// Every marker line in [text]: its 1-based line number and marker name.
Iterable<({int line, String name})> markerNames(String text) sync* {
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final match = _markerLine.firstMatch(lines[i]);
    if (match != null) yield (line: i + 1, name: match.group(2)!);
  }
}

final RegExp _releaseInlineMarker = RegExp(
  r'\s*<!--\s*x-release-please-version\s*-->',
);
final RegExp _releaseBlockMarkerLine = RegExp(
  r'^\s*<!--\s*x-release-please-(?:start-version|end)\s*-->\s*$',
);

/// Removes release-please version markers: inline
/// `<!-- x-release-please-version -->` comments and whole
/// `<!-- x-release-please-start-version -->` / `<!-- x-release-please-end -->`
/// lines. They only drive blueprint releases, so apps never see them.
String stripReleaseMarkers(String text) => text
    .split('\n')
    .where((line) => !_releaseBlockMarkerLine.hasMatch(line))
    .map((line) => line.replaceAll(_releaseInlineMarker, ''))
    .join('\n');
