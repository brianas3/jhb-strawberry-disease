import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api/client.dart';
import '../api/models.dart';
import '../app_services.dart';
import '../history.dart';
import '../theme.dart';
import '../widgets/sheets.dart';
import '../widgets/treatment.dart';
import '../widgets/ui.dart';
import 'photo_flow.dart';

/// Below this top probability the app does not name a disease. 0.58 is the validation threshold for 95% accuracy
/// on answered photos (reports/model_results_2026-12-03.md, README "Calibration and abstaining").
const confidentAbove = 0.58;

/// The result for one photo: sends it to the checker (or shows a saved result from History).
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.app, this.input, this.saved, this.savedPhoto, this.savedAt})
    : assert(input != null || saved != null);

  final AppServices app;
  final PhotoInput? input;

  /// A result reopened from History, with its thumbnail and date.
  final PredictResult? saved;
  final Uint8List? savedPhoto;
  final DateTime? savedAt;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  PredictResult? _result;
  AdvisorError? _error;
  int? _selected;
  late final DateTime _at = widget.savedAt ?? DateTime.now();

  Uint8List? get _photo => widget.input?.bytes ?? widget.savedPhoto;

  @override
  void initState() {
    super.initState();
    _result = widget.saved;
    if (_result != null) _selected = _confident(_result!) ? 0 : null;
    if (_result == null) _run();
  }

  bool _confident(PredictResult r) => r.top.probability >= confidentAbove;

  Future<void> _run() async {
    setState(() {
      _result = null;
      _error = null;
    });
    final app = widget.app, input = widget.input!;
    try {
      final r = await app.settings.client().predict(input.bytes, filename: input.filename);
      if (!mounted) return;
      setState(() {
        _result = r;
        _selected = _confident(r) ? 0 : null;
      });
      _save(r, input.bytes);
    } on AdvisorError catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _save(PredictResult r, Uint8List photo) async {
    final thumb = await widget.app.thumbnail(photo);
    await widget.app.history.add(
      HistoryEntry(
        id: _at.microsecondsSinceEpoch.toString(),
        at: _at,
        title: titleOf(r),
        confidence: r.top.probability,
        json: r.raw,
        thumb: thumb,
      ),
    );
  }

  /// Back to Scan, then the camera or gallery again (the picker opens straight from this tap).
  void _again(ImageSource source) {
    final nav = Navigator.of(context);
    nav.popUntil((route) => route.isFirst);
    pickPhoto(nav.context, widget.app, source);
  }

  void _share(PredictResult r) => showShare(context, 'Strawberry disease check: ${titleOf(r)}', shareText(r, _at));

  @override
  Widget build(BuildContext context) {
    final r = _result;
    if (r == null) return _pending();
    final selected = _selected == null ? null : r.predictions[_selected!];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PhotoHeader(bytes: _photo, label: 'AI photo guess, not confirmed'),
          Sheet(
            children: [
              Text(
                _confident(r) ? 'Most likely' : 'Result',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.muted),
              ),
              const SizedBox(height: 4),
              Semantics(header: true, child: Text(titleOf(r), style: display(34, height: 1.02))),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Tag(
                    _confident(r) ? '${percent(r.top.probability)} confidence' : 'Low confidence',
                    bold: true,
                    bg: _confident(r) ? C.chip : C.trapSoft,
                    fg: _confident(r) ? C.leaf : C.trapSoftInk,
                    border: null,
                  ),
                  Tag(formatDate(_at)),
                ],
              ),
              const SizedBox(height: 18),
              FieldCheck(
                _confident(r)
                    ? 'The model only compares your photo with 15 strawberry diseases. It cannot tell whether the photo '
                          'shows a strawberry plant. Look at the plant in the field before you act.'
                    : 'The model is not sure what this is: its best guess is only ${percent(r.top.probability)}. Take a '
                          'close-up in daylight, or tap a possibility below to read about it. Look at the plant in the '
                          'field before you act.',
              ),
              const SizedBox(height: 12),
              ExpertRow(
                title: 'Talk to a PCA before you spray',
                subtitle: 'A licensed Pest Control Adviser or your UC Cooperative Extension office.',
                onTap: () => _share(r),
              ),
              const SizedBox(height: 26),
              SectionTitle(
                'Possible diseases',
                subtitle: _confident(r)
                    ? 'Top ${r.predictions.length} from the model, most likely first. Tap one to read about it.'
                    : 'Top ${r.predictions.length} from the model. Tap one to read about it.',
              ),
              const SizedBox(height: 14),
              PredictionList(
                predictions: r.predictions,
                selected: _selected,
                onSelect: (i) => setState(() => _selected = i),
              ),
              if (selected != null) ...[
                const SizedBox(height: 26),
                DiseaseInfo(prediction: selected),
                const SizedBox(height: 26),
                TreatmentSection(prediction: selected),
              ],
              const SizedBox(height: 26),
              const CaliforniaNotice(),
              const SizedBox(height: 24),
            ],
          ),
        ],
      ),
      bottomNavigationBar: BottomActions(
        left: OutlinedButton(onPressed: () => _share(r), child: const Text('Share with PCA')),
        right: FilledButton.icon(
          onPressed: () => _again(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined, size: 18),
          label: const Text('New scan'),
        ),
      ),
    );
  }

  Widget _pending() => Scaffold(
    body: ListView(
      padding: EdgeInsets.zero,
      children: [
        PhotoHeader(bytes: _photo),
        Sheet(
          children: _error == null
              ? [
                  const LinearProgressIndicator(minHeight: 3),
                  const SizedBox(height: 18),
                  Text('Checking your photo', style: display(26)),
                  const SizedBox(height: 8),
                  const Text(
                    'The model compares your photo with 15 strawberry diseases. The first check after the server '
                    'starts can take up to a minute.',
                    style: TextStyle(fontSize: 15, height: 1.5, color: C.muted),
                  ),
                ]
              : [
                  Text('No result yet', style: display(26)),
                  const SizedBox(height: 8),
                  Text(_error!.message, style: const TextStyle(fontSize: 16, height: 1.5)),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _run,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
        ),
      ],
    ),
  );
}

/// The headline of a result (also its History title). Never names a disease the model is not sure about.
String titleOf(PredictResult r) => r.top.probability >= confidentAbove ? r.top.name : 'Not sure what this is';

/// The result as plain text for a PCA: the guess, the possibilities, and the database's treatment candidates with
/// how well each one is verified.
String shareText(PredictResult r, DateTime at) {
  final b = StringBuffer('Strawberry disease check, ${formatDate(at)}\n');
  b.writeln('AI photo guess, not confirmed. The model only compares 15 strawberry diseases.');
  b.writeln('\nPossible diseases:');
  for (final (i, p) in r.predictions.indexed) {
    b.writeln('${i + 1}. ${p.name}: ${percent(p.probability)}');
  }
  final top = r.top;
  if (top.probability >= confidentAbove) {
    b.writeln('\nTreatment candidates for ${top.name} (reference only, not verified for California use):');
    if (top.treatments.isEmpty) b.writeln('- None in the database.');
    for (final t in top.treatments) {
      final p = t.product;
      b.writeln(
        '- ${p?.name ?? 'Unknown product'}'
        '${p == null || p.activeIngredient.isEmpty ? '' : ' (${p.activeIngredient})'}: '
        '${t.applicationRate.isEmpty ? 'application rate not available' : t.applicationRate} '
        '[${verificationLabel(t.verificationStatus)}; ${registrationLabel(t.localRegistrationStatus)}]',
      );
    }
  }
  b.write('\nSent from the Strawberry Disease Advisor (capstone prototype). Follow the product label and confirm '
      'with a licensed PCA before any treatment.');
  return b.toString();
}
