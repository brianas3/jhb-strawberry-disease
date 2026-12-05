import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'models.dart';

/// A failure the farmer can act on; [message] is shown as is.
class AdvisorError implements Exception {
  AdvisorError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Same limit as the backend (`MAX_UPLOAD_BYTES` in src/api.py): 10 MiB.
const maxUploadBytes = 10 * 1024 * 1024;

/// Checks a photo before upload. Returns a message for the farmer, or null when the file looks fine.
/// Looks at the file's first bytes, not its name, so a renamed file is caught. The backend stays the judge.
String? validatePhoto(Uint8List bytes) {
  if (bytes.isEmpty) return 'The photo is empty. Choose another one.';
  if (bytes.length > maxUploadBytes) {
    final mb = (bytes.length / (1024 * 1024)).toStringAsFixed(1);
    return 'The photo is $mb MB. The limit is 10 MB. Choose a smaller photo.';
  }
  final jpeg = bytes.length > 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
  final png = bytes.length > 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47;
  final webp =
      bytes.length > 12 &&
      String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
  if (!jpeg && !png && !webp) return 'This file type is not supported. Use a JPEG, PNG or WebP photo.';
  return null;
}

/// HTTP client for the JHB Strawberry Disease API.
class AdvisorClient {
  AdvisorClient({required this.base, http.Client? inner}) : _http = inner ?? http.Client();

  /// API root, e.g. http://127.0.0.1:8000/ (always ends with a slash).
  final Uri base;
  final http.Client _http;

  Uri _u(String path) => base.resolve(path);

  /// POST /api/predict with one photo (multipart field `file`). The first request after the server starts loads
  /// the model, which can take about half a minute, so allow two minutes.
  Future<PredictResult> predict(Uint8List photo, {required String filename}) async {
    final req = http.MultipartRequest('POST', _u('api/predict'))
      ..files.add(http.MultipartFile.fromBytes('file', photo, filename: filename));
    final http.Response r;
    try {
      r = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 120)));
    } on TimeoutException {
      throw AdvisorError('The check took longer than two minutes. Try again.');
    } catch (_) {
      throw AdvisorError("Can't reach the disease checker. Check your connection and try again.");
    }
    final body = _body(r);
    if (r.statusCode != 200) throw AdvisorError(_errorMessage(r.statusCode, body));
    final result = PredictResult(body is Map ? body.cast<String, dynamic>() : const {});
    // Never show a made-up answer: an empty or malformed response is an error, not a result.
    if (result.isEmpty) throw AdvisorError('The checker sent back an answer the app cannot read. Try again.');
    return result;
  }

  Object? _body(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      return null;
    }
  }

  /// Maps the backend's status codes (src/api.py) to plain language.
  String _errorMessage(int status, Object? body) {
    final detail = body is Map ? body['detail'] : null;
    final text = detail is String ? detail : '';
    switch (status) {
      case 413:
        return 'The photo is too large (10 MB or 25 megapixels at most). Choose a smaller photo.';
      case 422:
        return text.isNotEmpty && text.contains('readable')
            ? 'The photo could not be read. Use a JPEG, PNG or WebP photo.'
            : 'The checker did not accept this photo. Try another one.';
      case 503:
        return text.contains('Supabase') || text.contains('treatment')
            ? 'Treatment information is unavailable right now. Try again in a few minutes.'
            : 'The photo check is unavailable right now. Try again in a few minutes.';
      default:
        return 'The checker answered $status. Try again in a minute.';
    }
  }
}
