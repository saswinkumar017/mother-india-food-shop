import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/theme.dart";

/// Shown when a Firebase identity is signed in but the shop has no active
/// customer record for it. It deliberately renders no prices, offers or
/// ordering controls: inactive and unknown roles are not customers yet.
class AccountStatusPage extends StatefulWidget {
  const AccountStatusPage({super.key, required this.user});

  final AuthUser user;

  @override
  State<AccountStatusPage> createState() => _AccountStatusPageState();
}

class _AccountStatusPageState extends State<AccountStatusPage> {
  bool _checking = false;
  String? _message;

  bool get _inactive => widget.user.role == "pending";

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _message = null;
    });
    await authService.refreshRole();
    if (!mounted) return;
    final user = authService.current.value;
    setState(() {
      _checking = false;
      // Only a confirmed inactive account gets the inactive wording; a failed
      // lookup leaves the role unknown and keeps the connection guidance.
      if (user?.role == "pending") {
        _message = "This account is still inactive.";
      } else if (user != null && !user.isMember) {
        _message = "Still cannot reach the shop. Check the connection and try again.";
      }
    });
  }

  Future<void> _signOut() => authService.signOut();

  @override
  Widget build(BuildContext context) {
    final email = widget.user.email;
    final scheme = Theme.of(context).colorScheme;
    final titleStyle = Theme.of(context).textTheme.headlineMedium?.copyWith(color: scheme.onSurface);
    return Scaffold(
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
                  _inactive ? "Account inactive" : "Access not confirmed",
                  textAlign: TextAlign.center,
                  style: titleStyle,
                ),
                const SizedBox(height: 10),
                Text(
                  _inactive
                      ? "This account is signed in, but it is not active. Ask at the counter to reactivate the account"
                      : "We could not confirm this account with the shop. Check the connection and try again",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: surfaceMuted(context), fontSize: 13.5, height: 1.55),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    email,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 22),
                if (_message != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.secondary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: scheme.secondary.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      _message!,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: readableTextOn(scheme.surface, preferred: scheme.onSurface)),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _checking ? null : _check,
                    style: surfaceFilledButtonStyle(context),
                    child: _checking
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: surfaceFilledForeground(context)),
                          )
                        : const Text("Check again"),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _checking ? null : _signOut,
                  style: surfaceTextButtonStyle(context),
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
