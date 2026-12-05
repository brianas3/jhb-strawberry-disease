import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api/client.dart';
import '../app_services.dart';
import '../camera/web_camera.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'camera_screen.dart';
import 'result_screen.dart';

/// A photo to analyze, from the camera or the gallery.
class PhotoInput {
  const PhotoInput({required this.bytes, required this.filename});

  final Uint8List bytes;
  final String filename;
}

final _picker = ImagePicker();

/// Take or choose a photo, then open its preview. Starts the picker before any await: browsers only open a file
/// or camera picker straight from the tap.
Future<void> pickPhoto(BuildContext context, AppServices app, ImageSource source) async {
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // A laptop browser would only open a file picker for the camera button, so it gets the in-page webcam.
  if (source == ImageSource.camera && kIsWeb && !onPhone && WebCamera.supported) {
    final jpeg = await nav.push<Uint8List>(MaterialPageRoute(builder: (_) => const CameraScreen()));
    if (jpeg != null) openPreview(nav, app, PhotoInput(bytes: jpeg, filename: 'webcam.jpg'));
    return;
  }
  final XFile? f;
  try {
    // 2048 px keeps the detail the model needs (it resizes to 256 px) and keeps uploads small on field networks.
    f = await _picker.pickImage(source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 90);
  } catch (_) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          source == ImageSource.camera
              ? 'The camera could not be opened. Upload a photo instead.'
              : 'The photo could not be opened.',
        ),
      ),
    );
    return;
  }
  if (f == null) return;
  final bytes = await f.readAsBytes();
  openPreview(nav, app, PhotoInput(bytes: bytes, filename: f.name.isEmpty ? 'photo.jpg' : f.name));
}

void openPreview(NavigatorState nav, AppServices app, PhotoInput input) {
  nav.push(MaterialPageRoute(builder: (_) => PreviewScreen(app: app, input: input)));
}

/// Step 1 of a scan: look at the photo, replace or remove it, then send it. Unsupported or oversized files are
/// explained here and cannot be sent.
class PreviewScreen extends StatefulWidget {
  const PreviewScreen({super.key, required this.app, required this.input});

  final AppServices app;
  final PhotoInput input;

  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  late PhotoInput _input = widget.input;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _problem = validatePhoto(_input.bytes);
  }

  Future<void> _replace() async {
    final messenger = ScaffoldMessenger.of(context);
    final XFile? f;
    try {
      f = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 90);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('The photo could not be opened.')));
      return;
    }
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    setState(() {
      _input = PhotoInput(bytes: bytes, filename: f!.name.isEmpty ? 'photo.jpg' : f.name);
      _problem = validatePhoto(bytes);
    });
  }

  void _analyze() {
    // Replace this screen with the result so Back from the result returns to Scan.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ResultScreen(app: widget.app, input: _input)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      padding: EdgeInsets.zero,
      children: [
        PhotoHeader(bytes: _input.bytes, label: 'Preview'),
        Sheet(
          children: [
            Semantics(header: true, child: Text('Check your photo', style: display(30))),
            const SizedBox(height: 8),
            const Text(
              'One leaf, fruit or crown, in focus and in daylight, works best. You can replace the photo or remove it '
              'before sending.',
              style: TextStyle(fontSize: 15, height: 1.5, color: C.muted),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 16),
              Container(
                key: const Key('photo-problem'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.berry, width: 1.5),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline_rounded, color: C.berry),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_problem!, style: const TextStyle(fontSize: 15, height: 1.45, color: C.berryText)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _problem == null ? _analyze : null,
              icon: const Icon(Icons.biotech_outlined, size: 20),
              label: const Text('Check for disease'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _replace,
              icon: const Icon(Icons.swap_horiz_rounded, size: 20),
              label: Text(onPhone ? 'Replace from gallery' : 'Replace with another file'),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: C.berryText, minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              label: const Text('Remove photo'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ],
    ),
  );
}
