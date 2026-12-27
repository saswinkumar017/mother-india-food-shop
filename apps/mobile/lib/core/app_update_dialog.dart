import "dart:async";

import "package:flutter/material.dart";

import "app_update.dart";
import "theme.dart";

/// Startup prompt shown while the running app is older than the published
/// release. Back and outside taps do not dismiss it; Later defers the update
/// for the current launch, and it closes once the installed build is confirmed
/// up to date (or the process restarts on the new build).
class StartupUpdateDialog extends StatefulWidget {
  const StartupUpdateDialog({super.key, required this.controller});

  final AppUpdateController controller;

  @override
  State<StartupUpdateDialog> createState() => _StartupUpdateDialogState();
}

class _StartupUpdateDialogState extends State<StartupUpdateDialog> {
  ShopColors get c => context.shop;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handlePhase);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handlePhase);
    super.dispose();
  }

  void _handlePhase() {
    if (!mounted) return;
    if (widget.controller.phase != AppUpdatePhase.updateAvailable) {
      Navigator.of(context).pop();
    }
  }

  Widget _noticeBox(String notice) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.line),
      ),
      child: Text(notice, style: TextStyle(color: c.ink, fontSize: 12.5, height: 1.4)),
    );
  }

  Widget _content(BuildContext context) {
    final c = context.shop;
    final controller = widget.controller;
    final latest = controller.latest;
    if (latest == null) return const SizedBox.shrink();
    final installed = controller.installed;
    final updating = controller.updating;
    final progress = controller.progress;
    final percent = progress == null ? null : (progress * 100).clamp(0, 100).round();
    final notice = controller.notice;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: c.brand.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.system_update_rounded, color: c.brand, size: 25),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Update available",
                    style: TextStyle(color: c.brand, fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "Version ${latest.versionName} is ready to install.",
                    style: TextStyle(color: c.ink, fontSize: 13.5, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Color.alphaBlend(c.brand.withValues(alpha: 0.07), c.card),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.brand.withValues(alpha: 0.24)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.verified_user_outlined, size: 18, color: c.leaf),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  installed == null
                      ? "The update installs in place, so you stay signed in."
                      : "You have version ${installed.versionName}. Version ${latest.versionName} installs in place — you stay signed in and your data stays on this phone.",
                  style: TextStyle(color: c.ink, fontSize: 12.5, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        if (updating) ...[
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const Key("startup-update-progress"),
              value: progress,
              minHeight: 8,
              color: c.brand,
              backgroundColor: c.brand.withValues(alpha: 0.14),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            percent != null ? "Downloading update… $percent%" : "Downloading update…",
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.brand),
          ),
        ],
        if (notice != null) ...[
          const SizedBox(height: 14),
          _noticeBox(notice),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key("update-now"),
          onPressed: updating ? null : () => unawaited(controller.update()),
          icon: updating
              ? SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(strokeWidth: 2, color: c.card),
                )
              : const Icon(Icons.download_rounded, size: 19),
          label: Text(updating ? "Updating…" : "Update now"),
          style: FilledButton.styleFrom(
            backgroundColor: c.brand,
            foregroundColor: c.card,
            disabledBackgroundColor: c.brand.withValues(alpha: 0.55),
            disabledForegroundColor: c.card,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
        ),
        if (controller.canOpenDownloadPage) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key("app-update-browser"),
            onPressed: updating ? null : () => unawaited(controller.openDownloadPage()),
            icon: const Icon(Icons.open_in_browser_rounded, size: 18),
            label: const Text("Download in browser"),
            style: OutlinedButton.styleFrom(
              foregroundColor: c.brand,
              side: BorderSide(color: c.brand.withValues(alpha: 0.45)),
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextButton(
          key: const Key("update-later"),
          onPressed: updating ? null : () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: c.brand,
            disabledForegroundColor: c.brand.withValues(alpha: 0.45),
            minimumSize: const Size.fromHeight(44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          child: const Text("Later"),
        ),
        const SizedBox(height: 4),
        Text(
          "You can keep using this version and update another time.",
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 12, height: 1.35),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.shop;
    return PopScope(
      canPop: false,
      child: Dialog(
        key: const Key("startup-update-dialog"),
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => _content(context),
            ),
          ),
        ),
      ),
    );
  }
}
