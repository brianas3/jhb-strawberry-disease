import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// Running on a phone (also in its browser): wording says "phone", the camera button opens the phone's camera app.
bool get onPhone => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Oct 25, 2026".
String formatDate(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';

/// "98.1%", "0.4%", "<0.1%".
String percent(double p) {
  final v = p * 100;
  if (v > 0 && v < 0.1) return '<0.1%';
  return '${v.toStringAsFixed(1)}%';
}

String capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Mobile only: on any wider screen the whole app (sheets and snack bars included) is one phone-width column
/// on a darker backdrop, and every screen lays itself out for that width.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  static const width = 480.0;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= width) return child;
    return ColoredBox(
      color: C.backdrop,
      child: Center(
        child: Container(
          width: width,
          decoration: const BoxDecoration(
            color: C.ground,
            boxShadow: [BoxShadow(color: Color(0x1F000000), blurRadius: 30)],
          ),
          child: ClipRect(
            child: MediaQuery(
              data: mq.copyWith(size: Size(width, mq.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Small rounded label.
class Tag extends StatelessWidget {
  const Tag(
    this.text, {
    super.key,
    this.bold = false,
    this.bg = C.card,
    this.fg = C.ink,
    this.border = C.line,
    this.icon,
  });

  final String text;
  final bool bold;
  final Color bg, fg;
  final Color? border;
  final Widget? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      border: border == null ? null : Border.all(color: border!),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[icon!, const SizedBox(width: 6)],
        Flexible(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: fg, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
          ),
        ),
      ],
    ),
  );
}

/// White round back button that sits on a photo.
class BackCircle extends StatelessWidget {
  const BackCircle({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.92),
    shape: const CircleBorder(),
    child: IconButton(
      tooltip: 'Back',
      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: C.ink),
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    ),
  );
}

/// The photo at the top of a result, full width, with the back button.
class PhotoHeader extends StatelessWidget {
  const PhotoHeader({super.key, required this.bytes, this.height = 300, this.label, this.semantic = 'Your photo'});

  final Uint8List? bytes;
  final double height;
  final String? label;
  final String semantic;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (bytes != null)
          Image.memory(
            bytes!,
            fit: BoxFit.cover,
            semanticLabel: semantic,
            gaplessPlayback: true,
            // A file that is not a readable image (the preview says why) leaves the dark backdrop.
            errorBuilder: (_, _, _) => const ColoredBox(color: C.leafDeep),
          )
        else
          const ColoredBox(color: C.leafDeep),
        Positioned(top: MediaQuery.paddingOf(context).top + 16, left: 16, child: const BackCircle()),
        if (label != null)
          Positioned(
            left: 16,
            bottom: 44,
            child: Tag(
              label!,
              bold: true,
              bg: C.leafDeep.withValues(alpha: 0.86),
              fg: Colors.white,
              border: null,
              icon: const Icon(Icons.info_outline_rounded, size: 15, color: C.trap),
            ),
          ),
      ],
    ),
  );
}

/// The rounded sheet that overlaps the photo header.
class Sheet extends StatelessWidget {
  const Sheet({super.key, required this.children, this.color = C.ground});

  final List<Widget> children;
  final Color color;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(0, -28),
    child: Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

/// Yellow box: what to check in the field before acting.
class FieldCheck extends StatelessWidget {
  const FieldCheck(this.text, {super.key, this.title = 'Check in the field first'});

  final String title, text;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: C.trap, borderRadius: BorderRadius.circular(18)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.search_rounded, size: 26, color: C.trapInk),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.trapInk),
                ),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(fontSize: 15, height: 1.45, color: C.trapInk)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Berry-outlined row: talk to an expert.
class ExpertRow extends StatelessWidget {
  const ExpertRow({super.key, required this.title, required this.subtitle, this.onTap});

  final String title, subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: C.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: C.berry, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            const Icon(Icons.person_outline_rounded, color: C.berry, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: C.berryText, fontSize: 16),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 13, color: C.muted, height: 1.35)),
                ],
              ),
            ),
            if (onTap != null) const Icon(Icons.chevron_right_rounded, color: C.muted),
          ],
        ),
      ),
    ),
  );
}

/// One row of a grouped white card.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
    this.trailingNote,
    this.status,
    this.subtitle,
    this.onTap,
    this.accent = C.leaf,
    this.titleColor = C.ink,
  });

  final IconData icon;
  final String title;

  /// [trailing]: a short value at the right, with an optional small [trailingNote] under it. [status]: a longer
  /// value on its own line under the title (when it does not fit at the right), before the muted [subtitle].
  final String? trailing, trailingNote, status, subtitle;
  final VoidCallback? onTap;
  final Color accent, titleColor;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: subtitle == null && status == null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: titleColor),
                  ),
                  if (status != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      status!,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.ink),
                    ),
                  ],
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: const TextStyle(fontSize: 14, color: C.muted, height: 1.4)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(trailing!, style: const TextStyle(fontSize: 14, color: C.muted)),
                  if (trailingNote != null)
                    Text(trailingNote!, style: const TextStyle(fontSize: 12, color: C.muted, height: 1.3)),
                ],
              ),
            ],
            if (onTap != null) const Icon(Icons.chevron_right_rounded, color: C.muted),
          ],
        ),
      ),
    ),
  );
}

/// White card holding [InfoRow]s with dividers.
class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: C.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: C.line),
    ),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[if (i > 0) const Divider(height: 1, color: C.lineSoft), rows[i]],
      ],
    ),
  );
}

/// The bar at the bottom of a result: a secondary and a primary action.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.left, required this.right});

  final Widget left, right;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: C.card,
      border: Border(top: BorderSide(color: C.line)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
        child: Row(
          children: [
            Expanded(child: left),
            const SizedBox(width: 10),
            Expanded(child: right),
          ],
        ),
      ),
    ),
  );
}

/// Section title in the display face.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.subtitle});

  final String text;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(header: true, child: Text(text, style: display(22, width: 112))),
      if (subtitle != null) ...[
        const SizedBox(height: 2),
        Text(subtitle!, style: const TextStyle(fontSize: 14, color: C.muted)),
      ],
    ],
  );
}

/// The green band at the top of a tab.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, required this.subtitle, this.action});

  final String title, subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: C.leaf,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: display(26, color: Colors.white)),
                  ),
                  const SizedBox(height: 6),
                  Text(subtitle, style: const TextStyle(fontSize: 14, color: C.sage)),
                ],
              ),
            ),
            ?action,
          ],
        ),
      ),
    ),
  );
}
