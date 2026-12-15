import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/theme.dart";

/// Shown when a Supabase identity is signed in but the shop has not confirmed
/// it as a regular member. It deliberately renders no prices, credit, offers or
/// ordering controls: pending and unknown roles are not customers yet.
class AccountStatusPage extends StatefulWidget {
  const AccountStatusPage({super.key, required this.user});

  final AuthUser user;

  @override
  State<AccountStatusPage> createState() => _AccountStatusPageState();
}

class _AccountStatusPageState extends State<AccountStatusPage> {
  bool _checking = false;
  String? _message;

  bool get _pending => widget.user.role == "pending";

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _message = null;
    });
    await authService.refreshRole();
    if (!mounted) return;
    setState(() => _checking = false);
    final user = authService.current.value;
    if (user != null && !user.isMember) {
      setState(() => _message = "The shop still has not approved this account.");
    }
  }

  Future<void> _signOut() => authService.signOut();

  @override
  Widget build(BuildContext context) {
    final email = widget.user.email;
    return Scaffold(
      backgroundColor: cream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  padding: const EdgeInsets.all(9),
                  decoration: const BoxDecoration(color: paper, shape: BoxShape.circle),
                  child: Image.asset("assets/logo.png", fit: BoxFit.contain),
                ),
                const SizedBox(height: 22),
                Text(
                  _pending ? "Waiting for the counter" : "Access not confirmed",
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  _pending
                      ? "This account is signed in, but the shop has not approved it for regular access yet. Ask at the counter to approve the account"
                      : "We could not confirm this account with the shop. Check the connection and try again",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: muted, fontSize: 13.5, height: 1.55),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    email,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 22),
                if (_message != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: marigold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: marigold.withValues(alpha: 0.5)),
                    ),
                    child: Text(_message!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5)),
                  ),
                  const SizedBox(height: 14),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _checking ? null : _check,
                    child: _checking
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                        : const Text("Check again"),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _checking ? null : _signOut,
                  child: const Text("Sign out"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
