import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "core/auth_service.dart";
import "core/campaign_scope.dart";
import "core/notification_navigation.dart";
import "core/notifications.dart";
import "core/shop_chrome.dart";
import "core/theme.dart";
import "features/admin/admin_shell.dart";
import "features/auth/account_status_page.dart";
import "features/auth/auth_page.dart";
import "features/customer/customer_shell.dart";
import "features/landing/entry_screen.dart";

class MotherIndiaApp extends ConsumerWidget {
  const MotherIndiaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The campaign host sits above MaterialApp so one authoritative palette
    // reaches every route, dialog and overlay (admin, customer and auth),
    // instead of each shell re-theming its own subtree.
    return const CampaignHost(child: _CampaignApp());
  }
}

class _CampaignApp extends StatelessWidget {
  const _CampaignApp();

  @override
  Widget build(BuildContext context) {
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    return MaterialApp(
      title: "Mother India Food Shop",
      debugShowCheckedModeBanner: false,
      theme: campaignThemeFor(palette),
      navigatorKey: appNavigatorKey,
      home: const RootGate(),
    );
  }
}

/// Every cold launch opens on the campaign entry splash. After "Enter Shop"
/// signed-out visitors reach sign-in, active accounts enter their role's shell,
/// and inactive or unconfirmed accounts stay on the status gate. Returning from
/// the background does not replay the splash.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with WidgetsBindingObserver {
  bool _showSplash = true;
  bool _showAuth = false;
  bool? _adminView;
  bool _launchRoutesReleased = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    authService.current.addListener(_sync);
    // A notification that launches the app must not skip the entry splash;
    // it waits until the splash hands off to the restored destination.
    holdNotificationRoutesForLaunch();
  }

  @override
  void dispose() {
    cancelNotificationRouteHold();
    WidgetsBinding.instance.removeObserver(this);
    authService.current.removeListener(_sync);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Activation and deactivation happen at the counter; re-read the role when
    // the app comes back instead of trusting the role captured at sign-in.
    if (state == AppLifecycleState.resumed &&
        authService.ready.value &&
        authService.current.value != null) {
      authService.refreshRole();
      notificationsController.onAppResumed();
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

  void _enterShop() {
    if (!mounted || !_showSplash) return;
    // A signed-out tap opens sign-in once restore finishes; if a session is
    // still restoring, _sync clears this again as soon as the user arrives.
    final signedOut = authService.current.value == null;
    setState(() {
      _showSplash = false;
      _showAuth = signedOut;
    });
  }

  @override
  Widget build(BuildContext context) {
    final campaign = CampaignScope.maybeOf(context)?.campaign;
    return ValueListenableBuilder<bool>(
      valueListenable: authService.ready,
      builder: (context, ready, _) {
        return ValueListenableBuilder<AuthUser?>(
          valueListenable: authService.current,
          builder: (context, user, _) {
            final Widget screen;
            if (_showSplash) {
              screen = EntryScreen(
                key: const ValueKey("landing"),
                campaign: campaign,
                onEnter: _enterShop,
              );
            } else if (!ready) {
              screen = const _StartupScreen(key: ValueKey("startup-screen"));
            } else if (user == null) {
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
                  : EntryScreen(
                      key: const ValueKey("landing"),
                      campaign: campaign,
                      onEnter: () => setState(() => _showAuth = true),
                    );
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
            if (!_showSplash && ready && !_launchRoutesReleased) {
              _launchRoutesReleased = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) releaseNotificationRoutesAfterLaunch();
              });
            }
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: screen,
            );
          },
        );
      },
    );
  }
}

/// Branded bridge shown only when "Enter Shop" is tapped while the session is
/// still restoring. It never exposes a shell before the role is known.
class _StartupScreen extends StatelessWidget {
  const _StartupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = readableTextOn(scheme.primary, preferred: scheme.onPrimary);
    return Scaffold(
      backgroundColor: scheme.primary,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BrandMark(
                size: 92,
                backgroundColor: paper,
                ringColor: foreground.withValues(alpha: 0.32),
                ringWidth: 1.5,
                shadows: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                "Mother India Food Shop",
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
