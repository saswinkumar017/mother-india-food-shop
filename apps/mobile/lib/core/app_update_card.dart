import "dart:async";

import "package:flutter/material.dart";

import "app_update.dart";
import "theme.dart";

/// Clear green/red update status card shared by the customer Profile page and
/// the admin Shop settings page.
class AppUpdateCard extends StatefulWidget {
  const AppUpdateCard({super.key, this.controller, this.autoCheck = true});

  /// Optional controller for tests or pages that also read the installed
  /// version. When omitted the card owns and disposes its own controller.
  final AppUpdateController? controller;
  final bool autoCheck;

  @override
  State<AppUpdateCard> createState() => _AppUpdateCardState();
}

class _AppUpdateCardState extends State<AppUpdateCard> with WidgetsBindingObserver {
  ShopColors get c => context.shop;
  AppUpdateController? _owned;

  AppUpdateController get _controller => widget.controller ?? _owned!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.controller == null) _owned = AppUpdateController();
    if (widget.autoCheck && _controller.phase == AppUpdatePhase.idle) {
      unawaited(_controller.check());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.onAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _owned?.dispose();
    super.dispose();
  }

  Widget _card({
    required Key key,
    required Color accent,
    required Color background,
    required Color borderColor,
    required IconData icon,
    required String title,
    required Color titleColor,
    required String subtitle,
    List<Widget> children = const [],
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: titleColor)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(color: c.ink, fontSize: 12.5, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _checkAgain({required Color color, required bool enabled}) {
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        key: const Key("check-for-updates"),
        onPressed: enabled ? () => unawaited(_controller.check()) : null,
        icon: const Icon(Icons.refresh_rounded, size: 16),
        label: const Text("Check again"),
        style: TextButton.styleFrom(
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          visualDensity: VisualDensity.compact,
          textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _checking() {
    final installed = _controller.installed;
    return _card(
      key: const Key("app-update-checking"),
      accent: c.brand,
      background: c.card,
      borderColor: c.line,
      icon: Icons.sync_rounded,
      title: "Checking for updates…",
      titleColor: c.ink,
      subtitle: installed == null ? "Looking up the latest version of the app." : "Version ${installed.versionName} is installed.",
      children: [
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(minHeight: 4, color: c.brand, backgroundColor: c.line),
        ),
      ],
    );
  }

  Widget _noticeBox(String notice) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.line)),
      child: Text(notice, style: TextStyle(color: c.ink, fontSize: 12, height: 1.4)),
    );
  }

  Widget _upToDate() {
    final installed = _controller.installed!;
    final notice = _controller.notice;
    return _card(
      key: const Key("app-update-latest"),
      accent: c.leaf,
      background: Color.alphaBlend(c.leaf.withValues(alpha: 0.10), c.card),
      borderColor: c.leaf.withValues(alpha: 0.55),
      icon: Icons.check_circle_rounded,
      title: "You're on the latest version",
      titleColor: c.leaf,
      subtitle: "Version ${installed.versionName} is installed. No update is needed.",
      children: [
        if (notice != null) ...[
          const SizedBox(height: 10),
          _noticeBox(notice),
        ],
        const SizedBox(height: 4),
        _checkAgain(color: c.leaf, enabled: true),
      ],
    );
  }

  Widget _updateAvailable() {
    final installed = _controller.installed;
    final latest = _controller.latest!;
    final updating = _controller.updating;
    final progress = _controller.progress;
    final percent = progress == null ? null : (progress * 100).clamp(0, 100).round();
    final notice = _controller.notice;
    return _card(
      key: const Key("app-update-available"),
      accent: c.brand,
      background: Color.alphaBlend(c.brand.withValues(alpha: 0.09), c.card),
      borderColor: c.brand.withValues(alpha: 0.55),
      icon: Icons.system_update_rounded,
      title: "Update available",
      titleColor: c.brand,
      subtitle: installed == null
          ? "Version ${latest.versionName} is ready to install."
          : "You have version ${installed.versionName}. Version ${latest.versionName} is ready to install.",
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.verified_user_outlined, size: 14, color: c.leaf),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                "Updates in place — you stay signed in.",
                style: TextStyle(color: c.leaf, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        if (updating) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const Key("app-update-progress"),
              value: progress,
              minHeight: 6,
              color: c.brand,
              backgroundColor: c.brand.withValues(alpha: 0.14),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            percent != null ? "Downloading update… $percent%" : "Downloading update…",
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.brand),
          ),
        ],
        if (notice != null) ...[
          const SizedBox(height: 10),
          _noticeBox(notice),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key("update-now"),
          onPressed: updating ? null : () => unawaited(_controller.update()),
          icon: updating
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: c.card),
                )
              : const Icon(Icons.download_rounded, size: 18),
          label: Text(updating ? "Updating…" : "Update now"),
          style: FilledButton.styleFrom(
            backgroundColor: c.brand,
            foregroundColor: c.card,
            disabledBackgroundColor: c.brand.withValues(alpha: 0.55),
            disabledForegroundColor: c.card,
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ),
        if (_controller.canOpenDownloadPage) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key("app-update-browser"),
            onPressed: updating ? null : () => unawaited(_controller.openDownloadPage()),
            icon: const Icon(Icons.open_in_browser_rounded, size: 17),
            label: const Text("Download in browser"),
            style: OutlinedButton.styleFrom(
              foregroundColor: c.brand,
              side: BorderSide(color: c.brand.withValues(alpha: 0.45)),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 2),
        _checkAgain(color: c.brand, enabled: !updating),
      ],
    );
  }

  Widget _error(BuildContext context) {
    final c = context.shop;
    return _card(
      key: const Key("app-update-error"),
      accent: c.muted,
      background: c.card,
      borderColor: c.line,
      icon: Icons.cloud_off_rounded,
      title: "Couldn't check for updates",
      titleColor: c.ink,
      subtitle: _controller.errorMessage ?? "Check your connection and try again.",
      children: [
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key("check-for-updates"),
          onPressed: () => unawaited(_controller.check()),
          icon: const Icon(Icons.refresh_rounded, size: 17),
          label: const Text("Try again"),
          style: surfaceOutlinedButtonStyle(context).copyWith(
            minimumSize: WidgetStateProperty.all(const Size.fromHeight(44)),
            shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return switch (_controller.phase) {
          AppUpdatePhase.idle || AppUpdatePhase.checking => _checking(),
          AppUpdatePhase.upToDate => _upToDate(),
          AppUpdatePhase.updateAvailable => _updateAvailable(),
          AppUpdatePhase.error => _error(context),
        };
      },
    );
  }
}
