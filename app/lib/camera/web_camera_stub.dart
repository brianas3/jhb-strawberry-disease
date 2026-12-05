import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// A camera failure the user can act on; [message] is shown as is.
class CameraError implements Exception {
  CameraError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Not available outside the browser.
class WebCamera {
  static bool get supported => false;

  Future<void> start() async => throw CameraError('The camera preview works in a browser only.');

  Widget preview() => const SizedBox.shrink();

  Future<Uint8List> capture() async => throw CameraError('The camera is not running.');

  void stop() {}
}
