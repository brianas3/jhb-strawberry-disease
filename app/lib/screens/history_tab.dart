import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_services.dart';
import '../history.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'result_screen.dart';

/// Past photo scans on this device; tap one to see it again.
class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key, required this.app, required this.onScan});

  final AppServices app;
  final VoidCallback onScan;

  void _open(BuildContext context, HistoryEntry e) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ResultScreen(app: app, saved: PredictResult(e.json), savedPhoto: e.thumb, savedAt: e.at),
      ),
    );
  }

  Future<void> _clear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('This removes all saved scans from this device.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear', style: TextStyle(color: C.berryText)),
          ),
        ],
      ),
    );
    if (ok == true) await app.history.clear();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListenableBuilder(
        listenable: app.history,
        builder: (context, _) => TabHeader(
          title: 'History',
          subtitle: 'Your scans, saved on this device only.',
          action: app.history.items.isEmpty
              ? null
              : TextButton(
                  onPressed: () => _clear(context),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: const Text('Clear'),
                ),
        ),
      ),
      Expanded(
        child: ListenableBuilder(
          listenable: app.history,
          builder: (context, _) {
            final items = app.history.items;
            if (items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.history_rounded, size: 48, color: C.sage),
                    const SizedBox(height: 12),
                    Text('No scans yet', style: display(22, width: 112)),
                    const SizedBox(height: 6),
                    const Text(
                      'Each photo you check is kept here, so you can read its result again in the field.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: C.muted),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: onScan,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Scan a plant'),
                    ),
                  ],
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _Row(entry: items[i], onTap: () => _open(context, items[i])),
            );
          },
        ),
      ),
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.onTap});

  final HistoryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final confident = entry.confidence >= confidentAbove;
    return Material(
      color: C.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: C.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: entry.thumb != null
                      ? Image.memory(entry.thumb!, fit: BoxFit.cover)
                      : ColoredBox(
                          color: C.chip,
                          child: const Icon(Icons.image_outlined, color: C.leaf),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatDate(entry.at),
                      style: const TextStyle(fontSize: 13, color: C.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tag(
                confident ? percent(entry.confidence) : 'Not sure',
                bold: true,
                bg: confident ? C.chip : C.trapSoft,
                fg: confident ? C.leaf : C.trapSoftInk,
                border: null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
