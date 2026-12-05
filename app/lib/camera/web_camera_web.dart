import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

/// A camera failure the user can act on; [message] is shown as is.
class CameraError implements Exception {
  CameraError(this.message);

  final String message;

  @override
  String toString() => message;
}

// Minimal DOM bindings (SDK only: dart:js_interop), just what the camera needs.
@JS('document')
external _Document get _document;

@JS('navigator.mediaDevices')
external _MediaDevices? get _mediaDevices;

extension type _Document._(JSObject _) implements JSObject {
  external JSObject createElement(String tag);
}

extension type _MediaDevices._(JSObject _) implements JSObject {
  external JSPromise<_Stream> getUserMedia(JSObject constraints);
}

extension type _Stream._(JSObject _) implements JSObject {
  external JSArray<_Track> getTracks();
}

extension type _Track._(JSObject _) implements JSObject {
  external void stop();
}

extension type _Style._(JSObject _) implements JSObject {
  external set width(String v);
  external set height(String v);
  external set objectFit(String v);
  external set background(String v);
}

extension type _Video._(JSObject _) implements JSObject {
  external _Style get style;
  external set srcObject(_Stream? s);
  external set muted(bool v);
  external void setAttribute(String name, String value);
  external JSPromise<JSAny?> play();
  external int get videoWidth;
  external int get videoHeight;
}

extension type _Canvas._(JSObject _) implements JSObject {
  external set width(int v);
  external set height(int v);
  external _Context2D getContext(String type);
  external String toDataURL(String type, num quality);
}

extension type _Context2D._(JSObject _) implements JSObject {
  external void drawImage(_Video image, num dx, num dy, num dw, num dh);
}

int _views = 0;

/// Live preview in a `<video>` platform view; [capture] grabs the current frame as a JPEG.
class WebCamera {
  WebCamera() : _viewType = 'strawberry-webcam-${_views++}' {
    _video = _Video._(_document.createElement('video'))
      ..muted = true
      ..setAttribute('playsinline', '')
      ..setAttribute('autoplay', '');
    _video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit =
          'contain' // show the whole frame that will be sent
      ..background = '#000';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _video);
  }

  final String _viewType;
  late final _Video _video;
  _Stream? _stream;

  /// Browsers expose the camera only on HTTPS (or localhost).
  static bool get supported => _mediaDevices != null;

  Future<void> start() async {
    final devices = _mediaDevices;
    if (devices == null) throw CameraError('This browser gives no camera access here. Choose a photo file instead.');
    try {
      // Back camera when there is one; ask for enough pixels for the model's 1024 px input.
      _stream = await devices
          .getUserMedia(
            {
                  'audio': false,
                  'video': {
                    'facingMode': {'ideal': 'environment'},
                    'width': {'ideal': 1920},
                    'height': {'ideal': 1080},
                  },
                }.jsify()
                as JSObject,
          )
          .toDart;
    } catch (e) {
      final s = e.toString();
      throw CameraError(
        s.contains('NotAllowed') || s.contains('Permission')
            ? 'Camera access was blocked. Allow the camera for this site in the browser, or choose a photo file.'
            : s.contains('NotFound') || s.contains('DevicesNotFound')
            ? 'No camera was found on this computer. Choose a photo file instead.'
            : 'The camera could not be started. Close other apps that use it, or choose a photo file.',
      );
    }
    _video.srcObject = _stream;
    await _video.play().toDart;
  }

  Widget preview() => HtmlElementView(viewType: _viewType);

  Future<Uint8List> capture() async {
    final w = _video.videoWidth, h = _video.videoHeight;
    if (_stream == null || w == 0 || h == 0) throw CameraError('The camera is not ready yet. Try again in a second.');
    final canvas = _Canvas._(_document.createElement('canvas'))
      ..width = w
      ..height = h;
    canvas.getContext('2d').drawImage(_video, 0, 0, w, h);
    final url = canvas.toDataURL('image/jpeg', 0.92);
    return base64Decode(url.substring(url.indexOf(',') + 1));
  }

  void stop() {
    final s = _stream;
    if (s != null) {
      for (final t in s.getTracks().toDart) {
        t.stop();
      }
    }
    _stream = null;
    _video.srcObject = null;
  }
}
