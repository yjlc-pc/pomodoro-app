import 'dart:io' show File;

import 'package:flutter/widgets.dart';

/// Builds an image widget for a local file [pathOrUri], or returns `null` when
/// the platform cannot read local files.
///
/// `artUri` is named for a URI, and the most obvious thing for a host to put
/// there is `File(path).uri.toString()` — i.e. `file:///home/me/cover.jpg`.
/// `File` does not accept that form (it treats the whole string as a relative
/// path and silently fails to load), so normalise it first. A plain path
/// passes through untouched.
Widget? buildLocalImage({
  required String pathOrUri,
  required BoxFit fit,
  int? cacheWidth,
  required Widget Function() onError,
}) {
  final path = _toFilePath(pathOrUri);
  if (path == null || path.isEmpty) return null;
  return Image.file(
    File(path),
    fit: fit,
    cacheWidth: cacheWidth,
    errorBuilder: (_, __, ___) => onError(),
  );
}

/// Converts a `file:` URI into a filesystem path, or returns [value] unchanged
/// when it is already a path.
String? _toFilePath(String value) {
  if (!value.startsWith('file:')) return value;
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'file') return null;
  // `Uri.toFilePath` handles percent-escapes and the `file://host/` form.
  try {
    return uri.toFilePath();
  } on UnsupportedError {
    // e.g. a Windows `file:///C:/...` URI parsed on a POSIX host.
    return null;
  }
}
