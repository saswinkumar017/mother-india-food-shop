import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "core/app_update.dart";
import "core/app_update_dialog.dart";
import "core/auth_service.dart";
import "core/campaign_scope.dart";
import "core/new_year_campaign.dart";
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
  const MotherIndiaApp({super.key, this.updateController});

  /// Optional override for tests; production owns its startup update check.
  final AppUpdateController? updateController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The campaign host sits above MaterialApp so one authoritative palette
    // reaches every route, dialog and overlay (admin, customer and auth),
    // instead of each shell re-theming its own subtree.
    return CampaignHost(child: _CampaignApp(updateController: updateController));
  }
}

class _CampaignApp extends StatelessWidget {
  const _CampaignApp({this.updateController});

  final AppUpdateController? updateController;

  @override
  Widget build(BuildContext context) {
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    return MaterialApp(
      title: "Mother India Food Shop",
      debugShowCheckedModeBanner: false,
      theme: NewYearCampaign.active ? newYearTheme : campaignThemeFor(palette),
      navigatorKey: appNavigatorKey,
      home: RootGate(updateController: updateController),
    );
  }
}

/// Every cold launch opens on the campaign entry splash. Signed-out visitors
/// tap "Enter Shop" to reach sign-in. A restored session shows "Entering into
/// shop..." and opens its role's shell (or account gate) automatically after a
/// short beat. A pending update opens a modal after the splash; choosing Later
/// defers it for the current launch, while every fresh launch asks again.
/// Returning from the background does not replay the splash or update modal.
class RootGate extends StatefulWidget {
  const RootGate({super.key, this.updateController});

  final AppUpdateController? updateController;

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with WidgetsBindingObserver {
  static const _autoEnterDelay = Duration(seconds: 3);
  static const _updateModalDelay = Duration(seconds: 1);

  bool _showSplash = true;
  bool _showAuth = false;
  bool? _adminView;
  bool _launchRoutesReleased = false;
  Timer? _autoEnterTimer;
  late final AppUpdateController _updates;
  late final bool _ownsUpdates;
  bool _updateDialogOpen = false;
  bool _updateDeferred = false;
  bool _updatesSettled = false;
  bool _campaignPopupHandled = false;
  bool _updateModalReady = false;
  Timer? _updateModalTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    authService.current.addListener(_sync);
    authService.ready.addListener(_sync);
    // A notification that launches the app must not skip the entry splash;
    // it waits until the splash hands off to the restored destination.
    holdNotificationRoutesForLaunch();
    _updates = widget.updateController ?? AppUpdateController();
    _ownsUpdates = widget.updateController == null;
    _updatesSettled = _updates.phase == AppUpdatePhase.upToDate || _updates.phase == AppUpdatePhase.error;
    _updates.addListener(_onUpdateChanged);
    _scheduleAutoEntry();
    if (_updates.phase == AppUpdatePhase.idle) {
      unawaited(_updates.check());
    }
  }

  @override
  void dispose() {
    _autoEnterTimer?.cancel();
    _updateModalTimer?.cancel();
    _updates.removeListener(_onUpdateChanged);
    if (_ownsUpdates) _updates.dispose();
    cancelNotificationRouteHold();
    WidgetsBinding.instance.removeObserver(this);
    authService.current.removeListener(_sync);
    authService.ready.removeListener(_sync);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_updates.onAppResumed());
    // Activation and deactivation happen at the counter; re-read the role when
    // the app comes back instead of trusting the role captured at sign-in.
    if (authService.ready.value && authService.current.value != null) {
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
    _scheduleAutoEntry();
  }

  /// A restored, signed-in session waits briefly on the splash and then enters
  /// its next screen on its own. Signed-out launches keep the manual Enter Shop
  /// button; an unconfirmed restore never offers it.
  void _scheduleAutoEntry() {
    final shouldAutoEnter =
        _showSplash && authService.ready.value && authService.current.value != null;
    if (!shouldAutoEnter) {
      _autoEnterTimer?.cancel();
      _autoEnterTimer = null;
      return;
    }
    if (_autoEnterTimer != null) return;
    _autoEnterTimer = Timer(_autoEnterDelay, () {
      _autoEnterTimer = null;
      if (!mounted ||
          !_showSplash ||
          !authService.ready.value ||
          authService.current.value == null) {
        return;
      }
      _enterShop();
    });
  }

  void _enterShop() {
    if (!mounted || !_showSplash) return;
    _autoEnterTimer?.cancel();
    _autoEnterTimer = null;
    // A signed-out tap opens sign-in; a restored session clears _showAuth in
    // _sync as soon as its user is known.
    final signedOut = authService.current.value == null;
    setState(() {
      _showSplash = false;
      _showAuth = signedOut;
    });
    _startUpdateModalAfterSplash();
  }

  /// The update prompt waits until the splash has handed off plus one second,
  /// so a restored launch opens it four seconds after startup (three-second
  /// splash + one second) instead of covering the splash.
  void _startUpdateModalAfterSplash() {
    if (_updateModalReady || _updateModalTimer != null) return;
    _updateModalTimer = Timer(_updateModalDelay, () {
      _updateModalTimer = null;
      if (!mounted) return;
      _updateModalReady = true;
      _maybeShowUpdateDialog();
    });
  }

  void _onUpdateChanged() {
    if (!mounted) return;
    final settled = _updateDeferred || _updates.phase == AppUpdatePhase.upToDate || _updates.phase == AppUpdatePhase.error;
    if (settled != _updatesSettled) {
      setState(() => _updatesSettled = settled);
    }
    _maybeShowUpdateDialog();
  }

  void _maybeShowUpdateDialog() {
    if (!mounted || !_updateModalReady || _updateDialogOpen || _updateDeferred) return;
    if (_updates.phase != AppUpdatePhase.updateAvailable) return;
    _updateDialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _updateDeferred || _updates.phase != AppUpdatePhase.updateAvailable) {
        _updateDialogOpen = false;
        return;
      }
      unawaited(_presentUpdateDialog());
    });
    // A timer callback marks no widgets dirty; request a frame so the
    // post-frame callback runs and the prompt appears without user input.
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _presentUpdateDialog() async {
    final deferred = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      useSafeArea: true,
      builder: (_) => StartupUpdateDialog(controller: _updates),
    );
    _updateDialogOpen = false;
    if (!mounted) return;
    if (deferred == true) {
      // Later only defers for this launch. Nothing is persisted, so the next
      // fresh launch prompts again.
      setState(() {
        _updateDeferred = true;
        _updatesSettled = true;
      });
      return;
    }
    // If the dialog was closed without an update (for example the activity was
    // recreated), keep the pending prompt in front of the user.
    if (_updates.phase == AppUpdatePhase.updateAvailable) {
      _maybeShowUpdateDialog();
    }
  }

  @override
  Widget build(BuildContext context) {
    final campaign = CampaignScope.maybeOf(context)?.campaign;
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    // Entry, sign-in and account status keep the familiar cream/paper theme
    // even while the built-in New Year skin is live for customers. AdminShell
    // applies its own restrained wine-and-gold chrome.
    Widget lightFrame(Widget child) => Theme(data: campaignThemeFor(palette), child: child);
    return ValueListenableBuilder<bool>(
      valueListenable: authService.ready,
      builder: (context, ready, _) {
        return ValueListenableBuilder<AuthUser?>(
          valueListenable: authService.current,
          builder: (context, user, _) {
            final Widget screen;
            if (_showSplash) {
              final showEnterShop = ready && user == null;
              screen = lightFrame(EntryScreen(
                key: const ValueKey("landing"),
                campaign: campaign,
                buttonLabel: showEnterShop ? "Enter Shop" : "Entering into shop...",
                onEnter: showEnterShop ? _enterShop : null,
              ));
            } else if (!ready) {
              screen = lightFrame(const _StartupScreen(key: ValueKey("startup-screen")));
            } else if (user == null) {
              // Auth replaces the landing page in place, so the system back
              // gesture must return to the shopfront rather than closing the app.
              screen = _showAuth
                  ? lightFrame(PopScope(
                      canPop: false,
                      onPopInvokedWithResult: (didPop, _) {
                        if (!didPop) setState(() => _showAuth = false);
                      },
                      child: AuthPage(key: const ValueKey("auth"), onBack: () => setState(() => _showAuth = false)),
                    ))
                  : lightFrame(EntryScreen(
                      key: const ValueKey("landing"),
                      campaign: campaign,
                      onEnter: () => setState(() => _showAuth = true),
                    ));
            } else if (!user.isMember) {
              screen = lightFrame(AccountStatusPage(key: ValueKey("account-status-${user.role}"), user: user));
            } else if (user.isAdmin && (_adminView ?? true)) {
              screen = AdminShell(
                key: const ValueKey("admin"),
                onCustomerView: () => setState(() => _adminView = false),
              );
            } else {
              screen = CustomerShell(
                key: const ValueKey("customer"),
                onAdminView: user.isAdmin ? () => setState(() => _adminView = true) : null,
                allowCampaignPopup: _updatesSettled && !_campaignPopupHandled,
                onCampaignPopupHandled: () {
                  if (!mounted || _campaignPopupHandled) return;
                  setState(() => _campaignPopupHandled = true);
                },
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
