import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';
import 'ui.dart';

/// Bottom sheet in the reference style: rounded top, content padded above the keyboard.
Future<T?> showAppSheet<T>(BuildContext context, Widget Function(BuildContext) child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
  builder: (ctx) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: child(ctx),
    ),
  ),
);

/// Send a result to a PCA: copy the text, or open email or WhatsApp with it.
Future<void> showShare(BuildContext context, String subject, String text) => showAppSheet<void>(
  context,
  (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Share with a PCA', style: display(22, width: 112)),
      const SizedBox(height: 4),
      const Text(
        'Sends the result as text. Attach the photo yourself if needed.',
        style: TextStyle(fontSize: 14, color: C.muted),
      ),
      const SizedBox(height: 14),
      RowGroup(
        rows: [
          InfoRow(
            icon: Icons.copy_rounded,
            title: 'Copy text',
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Copied. Paste it in a message.')));
            },
          ),
          InfoRow(
            icon: Icons.mail_outline_rounded,
            title: 'Email',
            onTap: () => launchUrl(emailShareUri(subject, text)),
          ),
          InfoRow(
            icon: Icons.chat_outlined,
            title: 'WhatsApp',
            onTap: () => launchUrl(whatsAppShareUri(text), mode: LaunchMode.externalApplication),
          ),
        ],
      ),
    ],
  ),
);

/// mailto: with the subject and body percent-encoded (RFC 6068: spaces as %20, never "+").
Uri emailShareUri(String subject, String text) =>
    Uri.parse('mailto:?subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(text)}');

/// WhatsApp's click-to-chat link: the text is prefilled, the farmer picks the contact.
Uri whatsAppShareUri(String text) => Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');

/// Opens a link from the database in the browser, only when it is an http(s) address.
Future<void> openLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
