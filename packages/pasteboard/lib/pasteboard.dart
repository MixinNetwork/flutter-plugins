import 'dart:async';
import 'dart:typed_data';

import 'src/pasteboard_platform_web.dart'
    if (dart.library.io) 'src/pasteboard_platform_io.dart';

class Pasteboard {
  /// Returns the image data of the pasteboard.
  ///
  /// available on iOS, Desktop, Web, Android
  ///
  /// iOS: runs off the main thread, in order with [writeImage]. Await it
  /// before calling [text], [writeText] or Flutter's `Clipboard` if the
  /// order matters.
  static Future<Uint8List?> get image => pasteboard.image;

  /// only available on Windows and the web.
  /// Get "HTML format" from system pasteboard.
  /// HTML format: https://docs.microsoft.com/en-us/previous-versions/windows/internet-explorer/ie-developer/platform-apis/aa767917(v=vs.85)
  static Future<String?> get html => pasteboard.html;

  /// available on iOS, Android, Web
  ///
  /// set image data to system pasteboard.
  ///
  /// iOS: runs off the main thread, in order with [image]. Await it before
  /// calling [text], [writeText] or Flutter's `Clipboard` if the order
  /// matters.
  static Future<void> writeImage(Uint8List? image) =>
      pasteboard.writeImage(image);

  /// available on Desktop, iOS, Android.
  ///
  /// Android: paths are content uris, must read by content resolver.
  ///
  /// iOS: returns local file URL paths when available; image-only clipboard
  /// contents may not expose file paths.
  ///
  /// Get files from system pasteboard.
  static Future<List<String>> files() => pasteboard.files();

  /// available on Desktop, iOS, Android.
  ///
  /// Set files to system pasteboard.
  ///
  /// Android: requires FileProvider (`${applicationId}.provider`) as documented
  /// in the README. Returns `false` if FileProvider is missing or a path is
  /// invalid.
  ///
  /// iOS: decodable images are written via `UIPasteboard.images`; other files
  /// use `NSItemProvider` / `setItems`.
  static Future<bool> writeFiles(List<String> files) =>
      pasteboard.writeFiles(files);

  /// Available on all platforms.
  /// Get text from system pasteboard.
  static Future<String?> get text => pasteboard.text;

  /// Available on all platforms.
  /// Set text to system pasteboard.
  static void writeText(String value) => pasteboard.writeText(value);
}
