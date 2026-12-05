import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app_services.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'photo_flow.dart';

/// Home: scan a plant (camera) or upload a photo.
class ScanTab extends StatelessWidget {
  const ScanTab({super.key, required this.app});

  final AppServices app;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const _Header(),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _ScanCard(onTap: () => pickPhoto(context, app, ImageSource.camera)),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => pickPhoto(context, app, ImageSource.gallery),
              icon: const Icon(Icons.image_outlined, size: 20),
              label: Text(onPhone ? 'Upload from gallery' : 'Upload a photo file'),
            ),
            const SizedBox(height: 24),
            Text('For best results', style: display(17, width: 112)),
            const SizedBox(height: 10),
            const RowGroup(
              rows: [
                InfoRow(
                  icon: Icons.wb_sunny_outlined,
                  title: 'Use daylight',
                  subtitle: 'Avoid flash glare and deep shade.',
                ),
                InfoRow(
                  icon: Icons.center_focus_strong_outlined,
                  title: 'Fill the frame',
                  subtitle: 'One affected leaf, fruit or crown, in focus.',
                ),
                InfoRow(
                  icon: Icons.photo_size_select_large_outlined,
                  title: 'JPEG, PNG or WebP, up to 10 MB',
                  subtitle: 'Other file types are not supported.',
                ),
              ],
            ),
            const SizedBox(height: 22),
            const Text(
              'The app compares your photo with 15 strawberry diseases. A photo guess is not a diagnosis: check in '
              'the field and talk to a licensed Pest Control Adviser (PCA) before applying any product.',
              style: TextStyle(fontSize: 13, height: 1.45, color: C.muted),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: C.leaf,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Row(
          children: [
            const _Mark(),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text('Strawberry Disease Advisor', style: display(19, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The dark scan card: viewfinder corners and the yellow shutter.
class _ScanCard extends StatelessWidget {
  const _ScanCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: C.leafDeep,
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 268,
        child: CustomPaint(
          painter: _Corners(),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  button: true,
                  label: 'Scan a plant with the camera',
                  excludeSemantics: true,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: C.trap,
                      border: Border.all(color: Colors.white, width: 5),
                      boxShadow: [BoxShadow(color: C.trap.withValues(alpha: 0.18), spreadRadius: 8)],
                    ),
                    child: const Icon(Icons.photo_camera_outlined, size: 38, color: C.trapInk),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Scan a plant', style: display(24, color: Colors.white, height: 1.1)),
                const SizedBox(height: 6),
                const Text('Leaf, fruit or crown, close up and in focus', style: TextStyle(fontSize: 14, color: C.sage)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Corners extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = C.trap
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const m = 22.0, l = 34.0, r = 10.0;
    for (final (x, y, sx, sy) in [
      (m, m, 1.0, 1.0),
      (size.width - m, m, -1.0, 1.0),
      (m, size.height - m, 1.0, -1.0),
      (size.width - m, size.height - m, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + sy * l)
          ..lineTo(x, y + sy * r)
          ..quadraticBezierTo(x, y, x + sx * r, y)
          ..lineTo(x + sx * l, y),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A small strawberry outline: the app's mark.
class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 28, height: 28, child: CustomPaint(painter: _Berry()));
}

class _Berry extends CustomPainter {
  const _Berry();

  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 28;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * k
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(14 * k, 25 * k)
        ..cubicTo(8.5 * k, 25 * k, 5 * k, 20.4 * k, 5 * k, 15.2 * k)
        ..cubicTo(5 * k, 10 * k, 9 * k, 7 * k, 14 * k, 7 * k)
        ..cubicTo(19 * k, 7 * k, 23 * k, 10 * k, 23 * k, 15.2 * k)
        ..cubicTo(23 * k, 20.4 * k, 19.5 * k, 25 * k, 14 * k, 25 * k),
      stroke..color = C.trap,
    );
    canvas.drawPath(
      Path()
        ..moveTo(14 * k, 7 * k)
        ..quadraticBezierTo(14 * k, 3.5 * k, 18 * k, 2.5 * k)
        ..moveTo(14 * k, 7 * k)
        ..quadraticBezierTo(11 * k, 4.5 * k, 8 * k, 5.8 * k),
      stroke..color = Colors.white,
    );
    final dot = Paint()..color = C.trap;
    for (final (x, y) in [(10.5, 12.5), (14.0, 11.5), (17.5, 12.5), (12.0, 16.0), (16.0, 16.0), (14.0, 20.0)]) {
      canvas.drawCircle(Offset(x * k, y * k), 0.9 * k, dot);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
