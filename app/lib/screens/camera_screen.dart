import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../camera/web_camera.dart';
import '../theme.dart';

/// In-page camera for laptops: live preview, one shutter button. Pops with the JPEG bytes, or null.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  final _camera = WebCamera();
  bool _ready = false, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _camera.start().then(
      (_) {
        if (mounted) setState(() => _ready = true);
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = e.toString());
      },
    );
  }

  @override
  void dispose() {
    _camera.stop();
    super.dispose();
  }

  Future<void> _shoot() async {
    setState(() => _busy = true);
    try {
      final Uint8List jpeg = await _camera.capture();
      if (mounted) Navigator.of(context).pop(jpeg);
    } on CameraError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Take a photo', style: display(20, color: Colors.white)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _error != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: t.bodyLarge?.copyWith(color: Colors.white),
                        ),
                      ),
                    )
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        _camera.preview(),
                        if (!_ready) const Center(child: CircularProgressIndicator(color: Colors.white)),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: _error != null
                  ? FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: C.ink),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Back'),
                    )
                  : Column(
                      children: [
                        Text(
                          'Hold the leaf, fruit or insect close and steady.',
                          style: t.bodyMedium?.copyWith(color: Colors.white70),
                        ),
                        const SizedBox(height: 14),
                        Semantics(
                          button: true,
                          label: 'Take photo',
                          excludeSemantics: true,
                          child: GestureDetector(
                            onTap: _ready && !_busy ? _shoot : null,
                            child: Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 4),
                              ),
                              padding: const EdgeInsets.all(5),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _ready && !_busy ? C.trap : Colors.white24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
