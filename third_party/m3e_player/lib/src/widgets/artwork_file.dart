// Web-safe indirection for local artwork files.
//
// `dart:io` does not exist on the web, so the real implementation lives behind a
// conditional import. On the web a local path is simply not loadable, and the
// caller's `onError` fallback is used instead.

export 'artwork_file_stub.dart' if (dart.library.io) 'artwork_file_io.dart';
