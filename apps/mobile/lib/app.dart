import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "core/auth_service.dart";
import "core/theme.dart";
import "features/admin/admin_shell.dart";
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

/// The whole app is behind authentication. A signed-out visitor sees the
/// shopfront landing page; the catalogue, card and admin tools are unreachable
/// until Firebase Auth returns a session.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  bool _showAuth = false;
  bool? _adminView;

  @override
  void initState() {
    super.initState();
    authService.current.addListener(_sync);
  }

  @override
  void dispose() {
    authService.current.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    if (!mounted) return;
    final user = authService.current.value;
    setState(() {
      if (user != null) _showAuth = false;
      if (user == null) _adminView = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AuthUser?>(
      valueListenable: authService.current,
      builder: (context, user, _) {
        final Widget screen;
        if (user == null) {
          screen = _showAuth
              ? AuthPage(key: const ValueKey("auth"), onBack: () => setState(() => _showAuth = false))
              : LandingPage(key: const ValueKey("landing"), onEnter: () => setState(() => _showAuth = true));
        } else if (_adminView ?? user.isAdmin) {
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
