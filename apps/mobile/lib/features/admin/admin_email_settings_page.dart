import "package:flutter/material.dart";

import "../../core/api_client.dart";
import "../../core/theme.dart";

/// Developer-only control for the Gmail account that sends login codes.
///
/// The App Password is write-only from the app: it can be replaced but is
/// never sent back to the device. Worker secrets stay as a fallback when no
/// saved settings exist.
class AdminEmailSettingsPage extends StatefulWidget {
  const AdminEmailSettingsPage({super.key});

  @override
  State<AdminEmailSettingsPage> createState() => _AdminEmailSettingsPageState();
}

class _AdminEmailSettingsPageState extends State<AdminEmailSettingsPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();

  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _obscure = true;
  String? _error;
  String? _notice;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await apiClient.get("/developer/email-settings");
      if (!mounted) return;
      setState(() {
        _data = data;
        final username = data["username"] as String? ?? "";
        if (username.isNotEmpty) _username.text = username;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = apiErrorMessage(error);
      });
    }
  }

  Future<void> _refresh() async {
    await _load();
  }

  Future<void> _save() async {
    if (_busy != null) return;
    final username = _username.text.trim();
    if (username.isEmpty) {
      setState(() {
        _error = "Enter the Gmail address that should send login codes.";
        _notice = null;
      });
      return;
    }
    final password = _password.text.trim();
    setState(() {
      _busy = "save";
      _error = null;
      _notice = null;
    });
    try {
      final data = await apiClient.patch("/developer/email-settings", {
        "username": username,
        if (password.isNotEmpty) "appPassword": password,
      });
      if (!mounted) return;
      setState(() {
        _data = data;
        _username.text = data["username"] as String? ?? username;
        _password.clear();
        _notice = "Email settings saved. Login codes will use this Gmail account.";
      });
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _sendTest() async {
    if (_busy != null) return;
    final username = _username.text.trim();
    if (username.isEmpty) {
      setState(() {
        _error = "Save a Gmail address first.";
        _notice = null;
      });
      return;
    }
    setState(() {
      _busy = "test";
      _error = null;
      _notice = null;
    });
    try {
      final result = await apiClient.post("/developer/email-settings/test", {"to": username});
      if (!mounted) return;
      final to = result["to"] as String? ?? username;
      setState(() => _notice = "Test email sent to $to.");
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _reset() async {
    if (_busy != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Remove saved Gmail settings?"),
        content: const Text("Email delivery falls back to the Worker secrets, if any are configured."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Keep")),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Remove")),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = "reset";
      _error = null;
      _notice = null;
    });
    try {
      final data = await apiClient.delete("/developer/email-settings");
      if (!mounted) return;
      setState(() {
        _data = data;
        _password.clear();
        _notice = "Saved settings removed.";
      });
    } catch (error) {
      if (mounted) setState(() => _error = apiErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  String _sourceLabel(String source) => switch (source) {
        "developer" => "Saved in the app",
        "worker" => "Using Worker secrets",
        _ => "Not configured",
      };

  @override
  Widget build(BuildContext context) {
    final data = _data ?? const <String, dynamic>{};
    final source = data["source"] as String? ?? "none";
    final username = data["username"] as String? ?? "";
    final hasPassword = data["hasPassword"] == true;
    final accent = surfaceAccent(context);
    return RefreshIndicator(
      color: accent,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [maroon, Color.lerp(maroon, marigold, 0.3)!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "GMAIL EMAIL DELIVERY",
                  style: TextStyle(
                    color: paper.withValues(alpha: 0.75),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _sourceLabel(source),
                  style: const TextStyle(color: paper, fontSize: 24, fontWeight: FontWeight.w800, height: 1.05),
                ),
                const SizedBox(height: 8),
                Text(
                  username.isEmpty ? "No Gmail sender configured yet." : username,
                  style: TextStyle(color: paper.withValues(alpha: 0.9), fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      hasPassword ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                      size: 16,
                      color: paper.withValues(alpha: 0.85),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        hasPassword ? "App Password saved" : "App Password needed",
                        style: TextStyle(color: paper.withValues(alpha: 0.85), fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 17, color: surfaceMuted(context)),
                const SizedBox(width: 9),
                const Expanded(
                  child: Text(
                    "Login codes are sent through Gmail SMTP. Use a Google account with 2-Step Verification, then create a 16-character App Password under Google Account → Security → App passwords. The saved App Password is never shown again.",
                    style: TextStyle(color: muted, fontSize: 11.5, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _Banner(key: const ValueKey("email-settings-error"), message: _error!, error: true),
          ],
          if (_notice != null) ...[
            const SizedBox(height: 12),
            _Banner(key: const ValueKey("email-settings-notice"), message: _notice!, error: false),
          ],
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  "Gmail sender",
                  style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey("email-settings-username"),
                  controller: _username,
                  enabled: _busy == null,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: "Gmail address",
                    prefixIcon: Icon(Icons.alternate_email_rounded, color: muted),
                    helperText: "For example, motherindia.shop@gmail.com",
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey("email-settings-password"),
                  controller: _password,
                  enabled: _busy == null,
                  obscureText: _obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: "Gmail App Password",
                    prefixIcon: const Icon(Icons.key_rounded, color: muted),
                    helperText: hasPassword
                        ? "Saved. Leave blank to keep it, or enter a new one to replace it."
                        : "16 characters from Google Account → App passwords.",
                    helperMaxLines: 3,
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: muted),
                      tooltip: _obscure ? "Show App Password" : "Hide App Password",
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const ValueKey("email-settings-save"),
                  onPressed: _busy == null ? _save : null,
                  child: SizedBox(
                    height: 22,
                    child: Center(
                      child: _busy == "save"
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                          : const Text("Save Gmail settings"),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey("email-settings-test"),
                  onPressed: _busy == null ? _sendTest : null,
                  icon: _busy == "test"
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_rounded, size: 17),
                  label: const Text("Send test email"),
                  style: surfaceOutlinedButtonStyle(context),
                ),
                const SizedBox(height: 6),
                TextButton(
                  key: const ValueKey("email-settings-reset"),
                  onPressed: _busy == null && source == "developer" ? _reset : null,
                  style: TextButton.styleFrom(foregroundColor: surfaceError(context)),
                  child: Text(_busy == "reset" ? "Removing..." : "Remove saved settings"),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            "Only the developer account can change these settings. When saved settings are present they take priority over Worker secrets; removing them uses Worker secrets again.",
            style: TextStyle(color: muted, fontSize: 11.5, height: 1.45),
          ),
          if (_loading && _data == null)
            const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({super.key, required this.message, required this.error});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? surfaceError(context) : surfaceSuccess(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(color: color, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}
