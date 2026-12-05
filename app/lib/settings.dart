import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api/client.dart';

/// Build-time server for app builds (`--dart-define=API_BASE=https://…/`). The web build leaves it empty and
/// talks to the site it was loaded from (the API serves the built app, see `src/api.py`).
const _buildBase = String.fromEnvironment('API_BASE');

/// Where the app finds the API, and the on-device storage shared with the scan history.
class Settings extends ChangeNotifier {
  Settings._(this._prefs, this._http);

  final SharedPreferences _prefs;
  final http.Client? _http;

  /// Shared with the scan history.
  SharedPreferences get prefs => _prefs;

  /// [inner] replaces the HTTP client (tests).
  static Future<Settings> load({http.Client? inner}) async => Settings._(await SharedPreferences.getInstance(), inner);

  /// The API root this app talks to.
  Uri get base {
    var s = _buildBase;
    if (s.isEmpty) {
      final o = Uri.base;
      return kIsWeb
          ? Uri(scheme: o.scheme, host: o.host, port: o.port, path: '/')
          : Uri.parse('http://127.0.0.1:8000/');
    }
    if (!s.endsWith('/')) s = '$s/';
    return Uri.parse(s);
  }

  AdvisorClient client() => AdvisorClient(base: base, inner: _http);
}
