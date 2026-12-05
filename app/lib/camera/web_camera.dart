/// In-page camera (browser getUserMedia) for laptops and desktops, where `<input capture>` only opens a file
/// picker. Phones keep their own camera app through image_picker (better focus and resolution).
/// Web only; other platforms get the stub, which reports [WebCamera.supported] = false.
library;

export 'web_camera_stub.dart' if (dart.library.js_interop) 'web_camera_web.dart';
