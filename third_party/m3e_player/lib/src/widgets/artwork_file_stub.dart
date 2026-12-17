import 'package:flutter/widgets.dart';

/// Builds an image widget for a local file [pathOrUri], or returns `null` when
/// the platform cannot read local files (the web).
///
/// Kept in its own library so `dart:io` is only imported where it exists.
Widget? buildLocalImage({
  required String pathOrUri,
  required BoxFit fit,
  int? cacheWidth,
  required Widget Function() onError,
}) {
  return null;
}
