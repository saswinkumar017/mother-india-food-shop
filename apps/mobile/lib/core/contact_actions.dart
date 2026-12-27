import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:url_launcher/url_launcher.dart";

import "contact.dart";
import "theme.dart";

typedef LaunchUri = Future<bool> Function(Uri uri);

Future<bool> _launch(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// Opens [uri] when a handler exists. Otherwise shows [fallback] so the
/// customer still gets the number or UPI ID to copy. Injected launchers keep
/// the widgets testable without a platform.
///
/// Links are attempted directly: Android package visibility can make
/// `canLaunchUrl` report false even when WhatsApp, a browser or a UPI app is
/// installed.
Future<void> _openOrFallback(
  BuildContext context,
  Uri uri, {
  required WidgetBuilder fallback,
  LaunchUri launch = _launch,
}) async {
  var opened = false;
  try {
    opened = await launch(uri);
  } catch (_) {
    opened = false;
  }
  if (opened || !context.mounted) return;
  await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: fallback);
}

class _CopySheet extends StatelessWidget {
  const _CopySheet({required this.title, required this.value, required this.label, required this.body});

  final String title;
  final String value;
  final String label;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(body, style: TextStyle(color: c.muted, fontSize: 13, height: 1.5)),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.line)),
              child: SelectableText(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: value));
                if (!context.mounted) return;
                Navigator.pop(context);
                messenger.showSnackBar(SnackBar(content: Text("$label copied.")));
              },
              icon: const Icon(Icons.copy_rounded),
              label: Text("Copy $label"),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens a WhatsApp chat with the shop. The prefilled [message] must stay
/// free of personal data (no names, phone numbers or amounts).
class WhatsAppAction extends StatelessWidget {
  const WhatsAppAction({
    super.key,
    required this.number,
    this.message,
    this.label = "WhatsApp",
    this.style,
    this.launch,
  });

  final String number;
  final String? message;
  final String label;
  final ButtonStyle? style;
  final LaunchUri? launch;

  @override
  Widget build(BuildContext context) {
    final digits = whatsappTargetDigits(number);
    if (digits == null) return const SizedBox.shrink();
    final link = whatsappContactLink(number, message: message);
    return OutlinedButton.icon(
      onPressed: () => _openOrFallback(
        context,
        Uri.parse(link),
        launch: launch ?? _launch,
        fallback: (context) => _CopySheet(
          title: "WhatsApp",
          value: "+$digits",
          label: "number",
          body: "WhatsApp could not be opened on this device. Copy the number and message the shop.",
        ),
      ),
      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
      label: Text(label),
      style: style,
    );
  }
}

/// Shows who will be paid, then opens the UPI chooser. It never claims the
/// payment succeeded: confirmation stays with the counter staff.
class UpiPayAction extends StatelessWidget {
  const UpiPayAction({
    super.key,
    required this.upiId,
    required this.payeeName,
    this.note = "",
    this.amountPaise,
    this.reference = "",
    this.launch,
  });

  final String upiId;
  final String payeeName;
  final String note;
  final int? amountPaise;
  final String reference;
  final LaunchUri? launch;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    if (!isValidUpiId(upiId)) return const SizedBox.shrink();
    final hasAmount = amountPaise != null && amountPaise! > 0;
    final uri = Uri.parse(
      upiPayUri(
        upiId: upiId,
        payeeName: payeeName,
        note: note,
        amountPaise: amountPaise,
        reference: reference,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.line)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "PAY AT THE COUNTER",
                style: TextStyle(color: c.muted, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.1),
              ),
              const SizedBox(height: 6),
              Text(payeeName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              const SizedBox(height: 2),
              Text(upiId, style: TextStyle(color: c.muted, fontSize: 12.5)),
              if (hasAmount) ...[
                const SizedBox(height: 8),
                Text(formatPaise(amountPaise!), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              ],
              const SizedBox(height: 8),
              Text(
                "After paying, show the payment screen to staff at the counter.",
                style: TextStyle(color: c.muted, fontSize: 12, height: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _openOrFallback(
            context,
            uri,
            launch: launch ?? _launch,
            fallback: (context) => _CopySheet(
              title: "UPI",
              value: upiId,
              label: "UPI ID",
              body: "No UPI app was found on this device. Copy the UPI ID and pay from any UPI app.",
            ),
          ),
          icon: const Icon(Icons.qr_code_2_rounded, size: 18),
          label: const Text("Open UPI app"),
          style: surfaceOutlinedButtonStyle(context),
        ),
      ],
    );
  }
}

/// Compact UPI button for order rows. Uses the same direct launch and copy
/// fallback as [UpiPayAction], without the full payment card.
class UpiPayButton extends StatelessWidget {
  const UpiPayButton({
    super.key,
    required this.upiId,
    required this.payeeName,
    this.note = "",
    this.amountPaise,
    this.reference = "",
    this.label = "Open UPI",
    this.style,
    this.launch,
  });

  final String upiId;
  final String payeeName;
  final String note;
  final int? amountPaise;
  final String reference;
  final String label;
  final ButtonStyle? style;
  final LaunchUri? launch;

  @override
  Widget build(BuildContext context) {
    if (!isValidUpiId(upiId)) return const SizedBox.shrink();
    final uri = Uri.parse(
      upiPayUri(
        upiId: upiId,
        payeeName: payeeName,
        note: note,
        amountPaise: amountPaise,
        reference: reference,
      ),
    );
    return OutlinedButton.icon(
      onPressed: () => _openOrFallback(
        context,
        uri,
        launch: launch ?? _launch,
        fallback: (context) => _CopySheet(
          title: "UPI",
          value: upiId,
          label: "UPI ID",
          body: "No UPI app was found on this device. Copy the UPI ID and pay from any UPI app.",
        ),
      ),
      icon: const Icon(Icons.qr_code_2_rounded, size: 18),
      label: Text(label),
      style: style,
    );
  }
}
