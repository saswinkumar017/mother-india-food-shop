import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "core/auth_service.dart";
import "core/theme.dart";
import "features/admin/admin_shell.dart";
import "features/auth/account_status_page.dart";
import "features/auth/auth_page.dart";
import "features/customer/customer_shell.dart";
import "features/landing/landing_page.dart";

class MotherIndiaApp extends ConsumerWidget {
  const MotherIndiaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: "Mother India Food Shop",
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      home: const RootGate(),
    );
  }
}

/// Signed-out visitors see the shopfront landing page with guest browsing.
/// Customer and admin tools require a verified Supabase session.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with WidgetsBindingObserver {
  bool _showAuth = false;
  bool? _adminView;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    authService.current.addListener(_sync);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    authService.current.removeListener(_sync);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Approval and revocation happen at the counter; re-read the role when the
    // app comes back instead of trusting the role captured at sign-in.
    if (state == AppLifecycleState.resumed && authService.current.value != null) {
      authService.refreshRole();
    }
  }

  void _sync() {
    if (!mounted) return;
    final user = authService.current.value;
    setState(() {
      if (user != null) _showAuth = false;
      if (user == null || !user.isAdmin) _adminView = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AuthUser?>(
      valueListenable: authService.current,
      builder: (context, user, _) {
        final Widget screen;
        if (user == null) {
          // Auth replaces the landing page in place, so the system back
          // gesture must return to the shopfront rather than closing the app.
          screen = _showAuth
              ? PopScope(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) setState(() => _showAuth = false);
                  },
                  child: AuthPage(key: const ValueKey("auth"), onBack: () => setState(() => _showAuth = false)),
                )
              : LandingPage(key: const ValueKey("landing"), onEnter: () => setState(() => _showAuth = true));
        } else if (!user.isMember) {
          screen = AccountStatusPage(key: ValueKey("account-status-${user.role}"), user: user);
        } else if (user.isAdmin && (_adminView ?? true)) {
          screen = AdminShell(
            key: const ValueKey("admin"),
            onCustomerView: () => setState(() => _adminView = false),
          );
        } else {
          screen = CustomerShell(
            key: const ValueKey("customer"),
            onAdminView: user.isAdmin ? () => setState(() => _adminView = true) : null,
          );
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: screen,
        );
      },
    );
  }
}
