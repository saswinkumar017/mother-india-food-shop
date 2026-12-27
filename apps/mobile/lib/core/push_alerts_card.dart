import "dart:async";

import "package:flutter/material.dart";

import "notifications.dart";
import "theme.dart";

/// Phone-alert opt-in card shared by the customer notification center and the
/// admin notifications page. Rendering never asks for permission; the OS prompt
/// only appears after the user taps the button. Hidden when push is unavailable.
class PushAlertsCard extends StatelessWidget {
  const PushAlertsCard({
    super.key,
    required this.controller,
    this.padding = EdgeInsets.zero,
    this.enableTitle = "Turn on phone alerts",
    this.enableDescription = "Get a banner for offers and order updates, even when the app is closed.",
    this.optedOutDescription = "Turn them back on to get a banner for offers, campaign launches and order updates.",
    this.enabledDescription = "Offers, campaign launches and order updates can show a banner on this phone.",
  });

  final NotificationsController controller;
  final EdgeInsetsGeometry padding;
  final String enableTitle;
  final String enableDescription;
  final String optedOutDescription;
  final String enabledDescription;

  Future<void> _enable(BuildContext context) async {
    final granted = await controller.requestPushPermission();
    if (!context.mounted || granted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text("Phone alerts are still off. You can enable them in system settings.")),
    );
  }

  Future<void> _disable(BuildContext context) async {
    final ok = await controller.disablePushAlerts();
    if (!context.mounted || ok) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text("Could not turn off phone alerts. Try again.")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.pushAvailable) return const SizedBox.shrink();
        final Widget card = controller.alertsEnabled
            ? _PushAlertsOnCard(
                busy: controller.disablingPush,
                description: enabledDescription,
                onDisable: () => unawaited(_disable(context)),
              )
            : _PushPermissionCard(
                busy: controller.requestingPermission,
                optedOut: controller.pushOptedOut && controller.permissionGranted,
                title: enableTitle,
                description: enableDescription,
                optedOutDescription: optedOutDescription,
                onEnable: () => unawaited(_enable(context)),
              );
        return Padding(padding: padding, child: card);
      },
    );
  }
}

class _PushPermissionCard extends StatelessWidget {
  const _PushPermissionCard({
    required this.busy,
    required this.optedOut,
    required this.title,
    required this.description,
    required this.optedOutDescription,
    required this.onEnable,
  });

  final bool busy;
  final bool optedOut;
  final String title;
  final String description;
  final String optedOutDescription;
  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.notifications_active_rounded, color: Theme.of(context).colorScheme.primary, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  optedOut ? "Phone alerts are off" : title,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  optedOut ? optedOutDescription : description,
                  style: TextStyle(color: c.muted, fontSize: 11.5, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            key: const Key("enable-push-alerts"),
            onPressed: busy ? null : onEnable,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: busy
                ? SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.card))
                : const Text("Turn on"),
          ),
        ],
      ),
    );
  }
}

class _PushAlertsOnCard extends StatelessWidget {
  const _PushAlertsOnCard({required this.busy, required this.description, required this.onDisable});

  final bool busy;
  final String description;
  final VoidCallback onDisable;

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.notifications_active_rounded, color: Theme.of(context).colorScheme.primary, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Phone alerts are on", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.ink)),
                    const SizedBox(height: 2),
                    Text(description, style: TextStyle(color: c.muted, fontSize: 11.5, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key("disable-push-alerts"),
              onPressed: busy ? null : onDisable,
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.primary,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              child: busy
                  ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text("Turn off phone alerts"),
            ),
          ),
        ],
      ),
    );
  }
}
