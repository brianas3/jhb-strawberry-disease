/// Typed views of the JHB Strawberry Disease API (`POST /api/predict`, src/api.py).
/// Parsing is lenient: unknown fields are ignored and missing ones fall back to empty values, so a new optional
/// field in the backend never breaks the app. A response with no usable prediction is rejected by the client.
library;

String _s(Object? v) => v == null ? '' : v.toString().trim();
Map<String, dynamic> _m(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<Map<String, dynamic>> _l(Object? v) =>
    v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : const [];

/// The treatment product row (`products`).
class Product {
  Product(Map<String, dynamic> j)
    : name = _s(j['name']),
      manufacturer = _s(j['manufacturer']),
      activeIngredient = _s(j['active_ingredient']),
      notes = _s(j['notes']),
      labelPdfUrl = _s(j['label_pdf_url']),
      tdsPdfUrl = _s(j['tds_pdf_url']);

  final String name, manufacturer, activeIngredient, notes, labelPdfUrl, tdsPdfUrl;
}

/// One disease → product link (`disease_treatments`), with how well it is verified.
class Treatment {
  Treatment(Map<String, dynamic> j)
    : id = (j['id'] as num?)?.toInt() ?? 0,
      role = _s(j['role']),
      applicationRate = _s(j['application_rate']),
      applicationMethod = _s(j['application_method']),
      notes = _s(j['notes']),
      verificationStatus = _s(j['verification_status']),
      sourceDocument = _s(j['source_document']),
      sourceUrl = _s(j['source_url']),
      localRegistrationStatus = _s(j['local_registration_status']),
      product = j['product'] is Map ? Product(_m(j['product'])) : null;

  final int id;
  final String role, applicationRate, applicationMethod, notes, verificationStatus;
  final String sourceDocument, sourceUrl, localRegistrationStatus;

  /// Null when the treatment row points at a product that is missing in the database.
  final Product? product;
}

/// The disease row (`diseases`). `symptoms` can be empty in the database; the UI then says so.
class Disease {
  Disease(Map<String, dynamic> j)
    : codeNumber = (j['code_number'] as num?)?.toInt() ?? 0,
      nameEn = _s(j['name_en']),
      pathogen = _s(j['pathogen']),
      category = _s(j['category']),
      symptoms = _s(j['symptoms']);

  final int codeNumber;
  final String nameEn, pathogen, category, symptoms;
}

/// One of the top-ranked classes of the model, with its disease record and treatments.
class Prediction {
  Prediction(Map<String, dynamic> j)
    : rank = (j['rank'] as num?)?.toInt() ?? 0,
      modelLabel = _s(j['model_label']),
      probability = ((j['probability'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0),
      disease = j['disease'] is Map ? Disease(_m(j['disease'])) : null,
      treatments = _l(j['treatments']).map(Treatment.new).toList(),
      issues = (j['issues'] is List ? (j['issues'] as List).map(_s).toList() : <String>[]);

  final int rank;
  final String modelLabel;

  /// 0 to 1, temperature-calibrated, averaged over four views of the photo.
  final double probability;
  final Disease? disease;
  final List<Treatment> treatments;

  /// Backend flags such as `disease_not_found` or `product_not_found`.
  final List<String> issues;

  /// The disease name for display; falls back to the model label when the database has no record.
  String get name {
    final n = disease?.nameEn ?? '';
    if (n.isNotEmpty) return n;
    return modelLabel.isEmpty ? 'Unknown disease' : modelLabel.split('_').map(_cap).join(' ');
  }

  static String _cap(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1);
}

/// The whole `/api/predict` response. Predictions are always sorted from the most to the least likely.
class PredictResult {
  PredictResult(Map<String, dynamic> j)
    : raw = j,
      predictions = (_l(j['predictions']).map(Prediction.new).where((p) => p.modelLabel.isNotEmpty).toList()
        ..sort((a, b) => b.probability.compareTo(a.probability))),
      imageSuitabilityStatus = _s(j['image_suitability_status']),
      treatmentUse = _s(j['treatment_use']);

  /// The response as received (this is what History stores).
  final Map<String, dynamic> raw;
  final List<Prediction> predictions;
  final String imageSuitabilityStatus, treatmentUse;

  Prediction get top => predictions.first;
  bool get isEmpty => predictions.isEmpty;

  /// The backend has not checked that the photo shows a strawberry (README: `not_evaluated`).
  bool get suitabilityUnchecked => imageSuitabilityStatus != 'checked';
}
