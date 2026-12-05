import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One past photo scan, kept on this device only.
class HistoryEntry {
  HistoryEntry({
    required this.id,
    required this.at,
    required this.title,
    required this.confidence,
    required this.json,
    this.thumb,
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
    id: j['id'] as String,
    at: DateTime.parse(j['at'] as String),
    title: j['title'] as String,
    confidence: (j['confidence'] as num).toDouble(),
    json: (j['json'] as Map).cast<String, dynamic>(),
    thumb: j['thumb'] == null ? null : base64Decode(j['thumb'] as String),
  );

  final String id, title;
  final DateTime at;

  /// Top prediction's probability, 0 to 1.
  final double confidence;

  /// The /api/predict response as received.
  final Map<String, dynamic> json;

  /// A small PNG of the photo.
  final Uint8List? thumb;

  Map<String, dynamic> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'title': title,
    'confidence': confidence,
    'json': json,
    if (thumb != null) 'thumb': base64Encode(thumb!),
  };
}

/// Newest first, at most [limit] entries (thumbnails keep it well under the browser's storage quota).
class HistoryStore extends ChangeNotifier {
  HistoryStore(this._prefs, {this.limit = 20}) {
    try {
      final raw = jsonDecode(_prefs.getString(_key) ?? '[]') as List;
      _items = raw.whereType<Map>().map((e) => HistoryEntry.fromJson(e.cast())).toList();
    } catch (_) {
      _items = []; // unreadable (older format): start empty
    }
  }

  static const _key = 'disease_history';
  final SharedPreferences _prefs;
  final int limit;
  late List<HistoryEntry> _items;

  List<HistoryEntry> get items => List.unmodifiable(_items);

  Future<void> add(HistoryEntry e) async {
    _items = [e, ..._items.where((x) => x.id != e.id)].take(limit).toList();
    await _save();
  }

  Future<void> clear() async {
    _items = [];
    await _save();
  }

  Future<void> _save() async {
    try {
      await _prefs.setString(_key, jsonEncode(_items.map((e) => e.toJson()).toList()));
    } catch (_) {
      // Storage full: keep the newest half and try once more.
      _items = _items.take(limit ~/ 2).toList();
      await _prefs.setString(_key, jsonEncode(_items.map((e) => e.toJson()).toList()));
    }
    notifyListeners();
  }
}

/// A PNG about [width] px wide, or null when the image can't be decoded.
Future<Uint8List?> makeThumbnail(Uint8List bytes, {int width = 240}) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}
