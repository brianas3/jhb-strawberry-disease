import 'dart:typed_data';

import 'history.dart';
import 'settings.dart';

/// What every screen needs: settings (the API address), the on-device history, and the thumbnail maker
/// (tests replace it, since image decoding needs a real engine).
class AppServices {
  AppServices({required this.settings, required this.history, this.thumbnail = makeThumbnail});

  final Settings settings;
  final HistoryStore history;
  final Future<Uint8List?> Function(Uint8List bytes) thumbnail;
}
