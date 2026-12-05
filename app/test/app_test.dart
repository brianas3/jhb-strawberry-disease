import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strawberry_disease_advisor/api/client.dart';
import 'package:strawberry_disease_advisor/api/models.dart';
import 'package:strawberry_disease_advisor/app_services.dart';
import 'package:strawberry_disease_advisor/history.dart';
import 'package:strawberry_disease_advisor/main.dart';
import 'package:strawberry_disease_advisor/screens/photo_flow.dart';
import 'package:strawberry_disease_advisor/screens/result_screen.dart';
import 'package:strawberry_disease_advisor/settings.dart';
import 'package:strawberry_disease_advisor/widgets/sheets.dart';

/// A real /api/predict answer, recorded from the running backend (DINOv2 probe + Supabase) for a powdery mildew
/// photo. Re-record it with `curl -F file=@photo.jpg http://127.0.0.1:8000/api/predict`.
Map<String, dynamic> recorded() =>
    jsonDecode(File('test/fixtures/predict_powdery_mildew.json').readAsStringSync()) as Map<String, dynamic>;

/// A 1x1 PNG, so the photo header has something to decode.
final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Map<String, dynamic> prediction(String label, String name, double p, {List<Map<String, dynamic>>? treatments}) => {
  'rank': 1,
  'model_label': label,
  'probability': p,
  'disease': {
    'code_number': 1,
    'model_label': label,
    'name_en': name,
    'pathogen': 'Pathogen of $name',
    'category': 'Fungus',
    'symptoms': null,
  },
  'treatments': treatments ?? [],
  'issues': <String>[],
};

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

Future<AppServices> services(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final settings = await Settings.load(inner: client);
  // Image decoding needs a real engine: tests skip thumbnails.
  return AppServices(settings: settings, history: HistoryStore(settings.prefs), thumbnail: (_) async => null);
}

Future<void> pumpResult(WidgetTester tester, AppServices app) async {
  await tester.binding.setSurfaceSize(const Size(480, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: ResultScreen(app: app, input: PhotoInput(bytes: Uint8List.fromList(png), filename: 'leaf.png')),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('models', () {
    test('parse the recorded backend response', () {
      final r = PredictResult(recorded());
      expect(r.predictions, hasLength(3));
      expect(r.top.modelLabel, 'powdery_mildew');
      expect(r.top.name, 'Powdery Mildew');
      expect(r.top.probability, closeTo(0.98, 0.01));
      expect(r.top.disease?.pathogen, 'Podosphaera aphanis');
      expect(r.top.disease?.symptoms, isEmpty, reason: 'the database has no symptom text yet');
      expect(r.top.treatments.map((t) => t.product?.name), containsAll(['Kyto 7', 'Mildew Cure']));
      expect(r.top.treatments.every((t) => t.localRegistrationStatus == 'not_verified'), isTrue);
      expect(r.suitabilityUnchecked, isTrue);
    });

    test('predictions are sorted from the highest to the lowest probability', () {
      final r = PredictResult({
        'predictions': [prediction('a', 'A', 0.1), prediction('b', 'B', 0.7), prediction('c', 'C', 0.2)],
      });
      expect(r.predictions.map((p) => p.modelLabel), ['b', 'c', 'a']);
    });

    test('a missing disease record falls back to the model label', () {
      final r = PredictResult({
        'predictions': [
          {'rank': 1, 'model_label': 'gray_mold', 'probability': 0.9, 'disease': null, 'treatments': [], 'issues': ['disease_not_found']},
        ],
      });
      expect(r.top.name, 'Gray Mold');
      expect(r.top.disease, isNull);
    });

    test('out-of-range or missing probabilities are clamped, not trusted', () {
      final r = PredictResult({
        'predictions': [
          {'model_label': 'x', 'probability': 4.2},
          {'model_label': 'y'},
        ],
      });
      expect(r.predictions.map((p) => p.probability), [1.0, 0.0]);
    });
  });

  group('validatePhoto', () {
    test('accepts JPEG, PNG and WebP', () {
      expect(validatePhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0])), isNull);
      expect(validatePhoto(png), isNull);
      expect(validatePhoto(Uint8List.fromList([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits, 0])), isNull);
    });

    test('rejects empty, unsupported and oversized files with a reason', () {
      expect(validatePhoto(Uint8List(0)), contains('empty'));
      expect(validatePhoto(Uint8List.fromList(utf8.encode('GIF89a.........'))), contains('not supported'));
      expect(validatePhoto(Uint8List.fromList(utf8.encode('%PDF-1.7 some pdf'))), contains('not supported'));
      final big = Uint8List(maxUploadBytes + 1)..setAll(0, [0xFF, 0xD8, 0xFF]);
      expect(validatePhoto(big), contains('10 MB'));
    });
  });

  group('AdvisorClient', () {
    Future<PredictResult> predictWith(http.Response Function(http.Request) handler) {
      final c = AdvisorClient(base: Uri.parse('http://x/'), inner: MockClient((r) async => handler(r)));
      return c.predict(Uint8List.fromList(png), filename: 'leaf.png');
    }

    test('posts the photo as multipart field "file" to /api/predict', () async {
      late http.Request seen;
      final r = await predictWith((req) {
        seen = req;
        return json(recorded());
      });
      expect(seen.method, 'POST');
      expect(seen.url.path, '/api/predict');
      expect(seen.headers['content-type'], startsWith('multipart/form-data'));
      expect(utf8.decode(seen.bodyBytes, allowMalformed: true), contains('name="file"'));
      expect(r.top.modelLabel, 'powdery_mildew');
    });

    test('maps backend errors to plain messages', () async {
      Future<String> messageFor(int status, Object body) async {
        try {
          await predictWith((_) => json(body, status));
        } on AdvisorError catch (e) {
          return e.message;
        }
        return 'no error';
      }

      expect(await messageFor(413, {'detail': 'Image must be at most 10 MiB.'}), contains('too large'));
      expect(await messageFor(422, {'detail': 'Upload a readable image.'}), contains('could not be read'));
      expect(await messageFor(503, {'detail': 'Could not read treatment records from Supabase.'}), contains('Treatment information'));
      expect(await messageFor(503, {'detail': 'Image inference failed.'}), contains('photo check is unavailable'));
      expect(await messageFor(500, {'detail': 'x'}), contains('500'));
    });

    test('a network failure says the checker cannot be reached', () async {
      final c = AdvisorClient(base: Uri.parse('http://x/'), inner: MockClient((_) async => throw http.ClientException('down')));
      expect(
        () => c.predict(Uint8List.fromList(png), filename: 'a.png'),
        throwsA(isA<AdvisorError>().having((e) => e.message, 'message', contains("Can't reach"))),
      );
    });

    test('an empty or malformed 200 is an error, never a result', () async {
      for (final body in [<String, dynamic>{}, {'predictions': []}, {'predictions': 'nope'}]) {
        expect(() => predictWith((_) => json(body)), throwsA(isA<AdvisorError>()));
      }
      expect(() => predictWith((_) => http.Response('<html>', 200)), throwsA(isA<AdvisorError>()));
    });
  });

  group('result screen', () {
    testWidgets('shows the top 3 with confidences, the info and the treatments from the response', (tester) async {
      final app = await services(MockClient((_) async => json(recorded())));
      await pumpResult(tester, app);

      expect(find.text('Powdery Mildew'), findsWidgets);
      expect(find.text('Foliar Nematode'), findsOneWidget);
      expect(find.text('Common Leaf Spot'), findsOneWidget);
      expect(find.text('98.1%'), findsOneWidget);
      expect(find.text('1.8%'), findsOneWidget);
      expect(find.text('<0.1%'), findsOneWidget);
      expect(find.text('Highest confidence'), findsOneWidget);
      // Disease information: symptoms are empty in the database, so the app says so instead of inventing text.
      expect(find.text('Podosphaera aphanis'), findsOneWidget);
      expect(find.text('Not available yet'), findsWidgets);
      // Treatments: both rows from the database, each flagged as not verified.
      expect(find.text('Kyto 7'), findsOneWidget);
      expect(find.text('Mildew Cure'), findsOneWidget);
      expect(find.text('Local registration not verified'), findsWidgets);
      expect(find.textContaining('Department of Pesticide Regulation'), findsOneWidget);
    });

    testWidgets('selecting another possibility shows its own treatments', (tester) async {
      final app = await services(MockClient((_) async => json(recorded())));
      await pumpResult(tester, app);
      expect(find.text('NemaOut'), findsNothing);
      await tester.tap(find.text('Foliar Nematode'));
      await tester.pumpAndSettle();
      expect(find.text('NemaOut'), findsOneWidget);
      expect(find.text('Mildew Cure'), findsNothing);
    });

    testWidgets('low confidence names no disease and shows no treatment until one is picked', (tester) async {
      final body = {
        'predictions': [prediction('gray_mold', 'Gray Mold', 0.31), prediction('powdery_mildew', 'Powdery Mildew', 0.29)],
        'image_suitability_status': 'not_evaluated',
      };
      final app = await services(MockClient((_) async => json(body)));
      await pumpResult(tester, app);
      expect(find.text('Not sure what this is'), findsOneWidget);
      expect(find.text('Low confidence'), findsOneWidget);
      expect(find.text('Treatment options'), findsNothing);
      await tester.tap(find.text('Gray Mold'));
      await tester.pumpAndSettle();
      expect(find.text('Treatment options'), findsOneWidget);
    });

    testWidgets('a disease with no treatments says information is unavailable', (tester) async {
      final body = {
        'predictions': [prediction('gray_mold', 'Gray Mold', 0.9)],
      };
      final app = await services(MockClient((_) async => json(body)));
      await pumpResult(tester, app);
      expect(find.text('No treatment information available'), findsOneWidget);
    });

    testWidgets('a failed check shows the error and a retry that works', (tester) async {
      var calls = 0;
      final app = await services(
        MockClient((_) async => ++calls == 1 ? json({'detail': 'Image inference failed.'}, 503) : json(recorded())),
      );
      await pumpResult(tester, app);
      expect(find.text('No result yet'), findsOneWidget);
      expect(find.textContaining('photo check is unavailable'), findsOneWidget);
      expect(find.text('Powdery Mildew'), findsNothing);
      expect(app.history.items, isEmpty, reason: 'a failed check is not saved');
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Powdery Mildew'), findsWidgets);
    });

    testWidgets('a successful result is saved to History and reopens from it', (tester) async {
      final app = await services(MockClient((_) async => json(recorded())));
      await pumpResult(tester, app);
      expect(app.history.items, hasLength(1));
      final entry = app.history.items.single;
      expect(entry.title, 'Powdery Mildew');
      expect(entry.confidence, closeTo(0.98, 0.01));

      // A client that always fails proves the reopened result comes from the device, not the network.
      final offline = await services(MockClient((_) async => throw http.ClientException('offline')));
      await tester.pumpWidget(
        MaterialApp(
          home: ResultScreen(app: offline, saved: PredictResult(entry.json), savedAt: entry.at),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mildew Cure'), findsOneWidget);
    });
  });

  group('preview screen', () {
    testWidgets('blocks an unsupported file and says why', (tester) async {
      final app = await services(MockClient((_) async => json(recorded())));
      await tester.binding.setSurfaceSize(const Size(480, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final input = PhotoInput(bytes: Uint8List.fromList(utf8.encode('GIF89a......')), filename: 'a.gif');
      await tester.pumpWidget(MaterialApp(home: PreviewScreen(app: app, input: input)));
      await tester.pump();
      expect(find.byKey(const Key('photo-problem')), findsOneWidget);
      expect(find.textContaining('not supported'), findsOneWidget);
      final send = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(send.onPressed, isNull);
    });

    testWidgets('a good photo can be sent and leads to the result', (tester) async {
      final app = await services(MockClient((_) async => json(recorded())));
      await tester.binding.setSurfaceSize(const Size(480, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final input = PhotoInput(bytes: Uint8List.fromList(png), filename: 'leaf.png');
      await tester.pumpWidget(MaterialApp(home: PreviewScreen(app: app, input: input)));
      await tester.pump();
      expect(find.byKey(const Key('photo-problem')), findsNothing);
      expect(find.textContaining('Replace'), findsOneWidget);
      expect(find.text('Remove photo'), findsOneWidget);
      await tester.tap(find.text('Check for disease'));
      await tester.pumpAndSettle();
      expect(find.text('Powdery Mildew'), findsWidgets);
    });
  });

  group('app shell', () {
    testWidgets('has the Scan and History tabs and an empty History message', (tester) async {
      final app = await services(MockClient((_) async => json(recorded())));
      await tester.binding.setSurfaceSize(const Size(480, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(AdvisorApp(app: app));
      await tester.pumpAndSettle();
      expect(find.text('Strawberry Disease Advisor'), findsOneWidget);
      expect(find.text('Scan a plant'), findsOneWidget);
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('No scans yet'), findsOneWidget);
    });
  });


  group('narrow phones', () {
    for (final width in [320.0, 360.0]) {
      testWidgets('result, preview and tabs fit in $width px without overflow', (tester) async {
        final app = await services(MockClient((_) async => json(recorded())));
        await tester.binding.setSurfaceSize(Size(width, 2600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final input = PhotoInput(bytes: Uint8List.fromList(png), filename: 'leaf.png');
        for (final home in [
          PreviewScreen(app: app, input: input),
          ResultScreen(app: app, input: input),
          HomeShell(app: app),
        ]) {
          await tester.pumpWidget(MaterialApp(home: home));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  group('share text', () {
    test('lists the possibilities and marks treatments as unverified', () {
      final text = shareText(PredictResult(recorded()), DateTime(2026, 12, 5));
      expect(text, contains('Dec 5, 2026'));
      expect(text, contains('1. Powdery Mildew: 98.1%'));
      expect(text, contains('Mildew Cure'));
      expect(text, contains('not verified for California use'));
      expect(text, contains('Local registration not verified'));
    });

    test('low confidence shares no treatment list', () {
      final r = PredictResult({
        'predictions': [prediction('gray_mold', 'Gray Mold', 0.3)],
      });
      expect(shareText(r, DateTime(2026, 12, 5)), isNot(contains('Treatment candidates')));
    });

    test('share links encode the text exactly', () {
      const t = 'Mildew & Rot: 1 gal/100 gal — "label"';
      expect(Uri.decodeComponent(emailShareUri('s', t).toString().split('body=').last), t);
      expect(Uri.decodeComponent(whatsAppShareUri(t).toString().split('text=').last), t);
    });
  });
}
