import "dart:async";
import "dart:math" as math;

import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "../../core/auth_service.dart";
import "../../core/campaign_scope.dart";
import "../../core/shop_chrome.dart";
import "../../core/theme.dart";

enum _AuthBusy { submit, google, reset, verify, resend }

/// Customer and shop sign-in. The palette follows the live campaign while the
/// cream/paper surfaces stay fixed, so festival colours never hurt legibility.
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> with SingleTickerProviderStateMixin {
  static final _emailPattern = RegExp(r"^[^@\s]+@[^@\s]+$");

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _otp = TextEditingController();
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();

  bool _signup = false;
  _AuthBusy? _busyAction;
  bool _obscure = true;
  String? _error;
  String? _notice;
  bool _noticeCanSignIn = false;
  bool _awaitingOtp = false;
  String _otpEmail = "";
  int _resendSeconds = 0;
  Timer? _otpTimer;

  bool get _busy => _busyAction != null;

  @override
  void initState() {
    super.initState();
    if (authService.hasPendingEmailOtp) {
      _awaitingOtp = true;
      _otpEmail = authService.pendingOtpEmail ?? "";
    }
  }

  @override
  void dispose() {
    _otpTimer?.cancel();
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _otp.dispose();
    _intro.dispose();
    super.dispose();
  }

  static bool _validEmail(String value) => _emailPattern.hasMatch(value.trim());

  void _clearError() {
    if (_error == null) return;
    setState(() => _error = null);
  }

  void _switchMode(bool next) {
    if (_busy || next == _signup) return;
    HapticFeedback.selectionClick();
    setState(() {
      _signup = next;
      _error = null;
      _notice = null;
      _noticeCanSignIn = false;
    });
  }

  Future<void> _google() async {
    if (_busy || _awaitingOtp) return;
    setState(() {
      _busyAction = _AuthBusy.google;
      _error = null;
    });
    try {
      await authService.signInWithGoogle();
    } catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    setState(() {
      _busyAction = _AuthBusy.submit;
      _error = null;
      _notice = null;
      _noticeCanSignIn = false;
    });
    try {
      if (_signup) {
        await authService.signUp(email: email, password: _password.text, name: _name.text);
      } else {
        await authService.signIn(email: email, password: _password.text);
      }
      TextInput.finishAutofillContext();
      if (mounted) _enterOtp(email);
    } catch (error) {
      if (!mounted) return;
      if (authService.hasPendingEmailOtp) {
        _enterOtp(email, error: _friendly(error));
      } else {
        setState(() => _error = _friendly(error));
      }
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  void _enterOtp(String email, {String? error}) {
    _otpTimer?.cancel();
    setState(() {
      _awaitingOtp = true;
      _otpEmail = email;
      _otp.clear();
      _notice = null;
      _noticeCanSignIn = false;
      _error = error;
    });
    _startResendTimer();
  }

  void _startResendTimer() {
    _otpTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _verifyOtp() async {
    if (_busy) return;
    final code = _otp.text.trim();
    if (!RegExp(r"^\d{6}$").hasMatch(code)) {
      setState(() => _error = "Enter the 6-digit code from your email.");
      return;
    }
    setState(() {
      _busyAction = _AuthBusy.verify;
      _error = null;
      _notice = null;
    });
    try {
      await authService.verifyEmailOtp(code);
    } catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _resendOtp() async {
    if (_busy || _resendSeconds > 0) return;
    setState(() {
      _busyAction = _AuthBusy.resend;
      _error = null;
      _notice = null;
    });
    try {
      await authService.resendEmailOtp();
      if (!mounted) return;
      setState(() => _notice = "A new code is on its way to $_otpEmail.");
      _startResendTimer();
    } catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _cancelOtp() async {
    if (_busy) return;
    _otpTimer?.cancel();
    await authService.cancelEmailOtp();
    if (!mounted) return;
    setState(() {
      _awaitingOtp = false;
      _otpEmail = "";
      _otp.clear();
      _resendSeconds = 0;
      _error = null;
      _notice = null;
      _noticeCanSignIn = false;
    });
  }

  List<Widget> _otpFields(Color onPrimary) {
    return [
      Text(
        "Check your email",
        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 6),
      Text(
        "Enter the 6-digit code we sent to $_otpEmail. It expires in 10 minutes.",
        style: const TextStyle(color: muted, fontSize: 13, height: 1.5),
      ),
      const SizedBox(height: 16),
      TextField(
        key: const ValueKey("auth-otp"),
        controller: _otp,
        enabled: !_busy,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        maxLength: 6,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        autofillHints: const [AutofillHints.oneTimeCode],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w600),
        onChanged: (_) => _clearError(),
        onSubmitted: (_) {
          if (!_busy) _verifyOtp();
        },
        decoration: const InputDecoration(
          labelText: "6-digit code",
          prefixIcon: Icon(Icons.mark_email_read_outlined, color: muted),
          counterText: "",
        ),
      ),
      if (_notice != null) ...[
        const SizedBox(height: 4),
        _NoticeBanner(message: _notice!),
      ],
      if (_error != null) ...[
        const SizedBox(height: 4),
        _ErrorBanner(message: _error!),
      ],
      const SizedBox(height: 14),
      FilledButton(
        key: const ValueKey("auth-otp-verify"),
        onPressed: _busy ? null : _verifyOtp,
        child: SizedBox(
          height: 22,
          child: Center(
            child: _busyAction == _AuthBusy.verify
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: onPrimary),
                  )
                : const Text("Verify & sign in"),
          ),
        ),
      ),
      const SizedBox(height: 4),
      TextButton(
        key: const ValueKey("auth-otp-resend"),
        onPressed: _busy || _resendSeconds > 0 ? null : _resendOtp,
        child: Text(_resendSeconds > 0 ? "Resend code in ${_resendSeconds}s" : "Resend code"),
      ),
      TextButton(
        key: const ValueKey("auth-otp-cancel"),
        onPressed: _busy ? null : _cancelOtp,
        child: const Text("Use a different email"),
      ),
    ];
  }

  Future<void> _forgot() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (!_validEmail(email)) {
      setState(() {
        _error = "Enter your email first, then tap Forgot password.";
        _notice = null;
        _noticeCanSignIn = false;
      });
      return;
    }
    setState(() {
      _busyAction = _AuthBusy.reset;
      _error = null;
      _notice = null;
      _noticeCanSignIn = false;
    });
    try {
      await authService.resetPassword(email);
      if (!mounted) return;
      setState(() {
        _notice = "Reset link sent to $email. Open the email to choose a new password, then sign in.";
        _noticeCanSignIn = false;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  String _friendly(Object error) {
    if (error is AuthFailure) return error.message;
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic);
    // The sign-in chrome follows the active campaign, exactly like the shop
    // screens; Default keeps the heritage maroon.
    final palette = CampaignScope.maybeOf(context)?.palette ?? CampaignPalette.base;
    final heroColors = _heroGradient(palette);
    final heroInk = _bestInkOn(heroColors);
    final heroAccent = _readableAccent(palette.accent, heroColors, heroInk);
    final paperAccent = _accentOnPaper(palette);
    final onPrimary = readableTextOn(palette.primary, preferred: paper);
    final overlay = (heroInk.computeLuminance() > 0.5 ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
      statusBarColor: Colors.transparent,
      systemStatusBarContrastEnforced: false,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Scaffold(
        backgroundColor: cream,
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Column(
            children: [
              _AuthHero(
                colors: heroColors,
                heroInk: heroInk,
                heroAccent: heroAccent,
                signup: _signup,
                busy: _busy,
                onBack: widget.onBack,
              ),
              Expanded(
                child: FadeTransition(
                  opacity: fade,
                  child: Container(
                    transform: Matrix4.translationValues(0, -18, 0),
                    decoration: BoxDecoration(
                      color: cream,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                      boxShadow: [
                        BoxShadow(
                          color: ink.withValues(alpha: 0.12),
                          blurRadius: 24,
                          offset: const Offset(0, -8),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: AutofillGroup(
                            child: Form(
                              key: _form,
                              // Re-check a field as soon as the visitor edits it, so a
                              // corrected value stops showing the previous error.
                              autovalidateMode: AutovalidateMode.onUserInteraction,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _FormCard(
                                    paperAccent: paperAccent,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        if (_awaitingOtp)
                                          ..._otpFields(onPrimary)
                                        else ...[
                                        _ModeToggle(
                                          palette: palette,
                                          selectedInk: onPrimary,
                                          signup: _signup,
                                          onChanged: _busy ? null : _switchMode,
                                        ),
                                        const SizedBox(height: 18),
                                        if (_signup) ...[
                                          TextFormField(
                                            // Stable keys keep Flutter from reusing the email or
                                            // password field's element when the form switches,
                                            // which mixed the typed values between fields.
                                            key: const ValueKey("auth-name"),
                                            controller: _name,
                                            enabled: !_busy,
                                            textInputAction: TextInputAction.next,
                                            textCapitalization: TextCapitalization.words,
                                            autofillHints: const [AutofillHints.name],
                                            onChanged: (_) => _clearError(),
                                            decoration: const InputDecoration(
                                              labelText: "Your name",
                                              prefixIcon: Icon(Icons.person_outline_rounded, color: muted),
                                            ),
                                            validator: (value) => _signup && (value == null || value.trim().isEmpty) ? "Enter your name" : null,
                                          ),
                                          const SizedBox(height: 12),
                                        ],
                                        TextFormField(
                                          key: const ValueKey("auth-email"),
                                          controller: _email,
                                          enabled: !_busy,
                                          keyboardType: TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autocorrect: false,
                                          enableSuggestions: false,
                                          autofillHints: const [AutofillHints.email],
                                          onChanged: (_) => _clearError(),
                                          decoration: const InputDecoration(
                                            labelText: "Email",
                                            prefixIcon: Icon(Icons.alternate_email_rounded, color: muted),
                                          ),
                                          validator: (value) => _validEmail(value ?? "") ? null : "Enter a valid email",
                                        ),
                                        const SizedBox(height: 12),
                                        TextFormField(
                                          key: const ValueKey("auth-password"),
                                          controller: _password,
                                          enabled: !_busy,
                                          obscureText: _obscure,
                                          textInputAction: TextInputAction.done,
                                          autofillHints: [_signup ? AutofillHints.newPassword : AutofillHints.password],
                                          onChanged: (_) => _clearError(),
                                          onFieldSubmitted: (_) {
                                            if (!_busy) _submit();
                                          },
                                          decoration: InputDecoration(
                                            labelText: "Password",
                                            helperText: _signup ? "Use at least 6 characters" : null,
                                            prefixIcon: const Icon(Icons.lock_outline_rounded, color: muted),
                                            suffixIcon: IconButton(
                                              onPressed: () => setState(() => _obscure = !_obscure),
                                              icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: muted),
                                              tooltip: _obscure ? "Show password" : "Hide password",
                                            ),
                                          ),
                                          validator: (value) => value == null || value.length < 6 ? "At least 6 characters" : null,
                                        ),
                                        if (!_signup)
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton(
                                              key: const ValueKey("auth-forgot"),
                                              onPressed: _busy ? null : _forgot,
                                              style: TextButton.styleFrom(
                                                foregroundColor: paperAccent,
                                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                              ),
                                              child: _busyAction == _AuthBusy.reset
                                                  ? Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        SizedBox(
                                                          width: 14,
                                                          height: 14,
                                                          child: CircularProgressIndicator(strokeWidth: 2, color: paperAccent),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        const Text("Sending link…", style: TextStyle(fontSize: 13)),
                                                      ],
                                                    )
                                                  : const Text("Forgot password?", style: TextStyle(fontSize: 13)),
                                            ),
                                          )
                                        else
                                          const SizedBox(height: 8),
                                        if (_notice != null) ...[
                                          const SizedBox(height: 4),
                                          _NoticeBanner(
                                            message: _notice!,
                                            actionLabel: _noticeCanSignIn ? "Go to sign in" : null,
                                            onAction: _noticeCanSignIn ? () => _switchMode(false) : null,
                                          ),
                                        ],
                                        if (_error != null) ...[
                                          const SizedBox(height: 4),
                                          _ErrorBanner(message: _error!),
                                        ],
                                        const SizedBox(height: 14),
                                        FilledButton(
                                          key: const ValueKey("auth-submit"),
                                          onPressed: _busy ? null : _submit,
                                          child: SizedBox(
                                            height: 22,
                                            child: Center(
                                              child: _busyAction == _AuthBusy.submit
                                                  ? SizedBox(
                                                      width: 20,
                                                      height: 20,
                                                      child: CircularProgressIndicator(strokeWidth: 2, color: onPrimary),
                                                    )
                                                  : FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Text(_signup ? "Create my account" : "Sign in"),
                                                          const SizedBox(width: 8),
                                                          const Icon(Icons.arrow_forward_rounded, size: 18),
                                                        ],
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (!_awaitingOtp) ...[
                                  const SizedBox(height: 16),
                                  const _OrDivider(),
                                  const SizedBox(height: 16),
                                  OutlinedButton(
                                    key: const ValueKey("auth-google"),
                                    onPressed: _busy ? null : _google,
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: paper,
                                      foregroundColor: ink,
                                      disabledForegroundColor: ink.withValues(alpha: 0.5),
                                      minimumSize: const Size.fromHeight(54),
                                      side: const BorderSide(color: line),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                      textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                    ),
                                    child: _busyAction == _AuthBusy.google
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: paperAccent),
                                          )
                                        : const FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                _GoogleMark(size: 20),
                                                SizedBox(width: 10),
                                                Text("Continue with Google"),
                                              ],
                                            ),
                                          ),
                                  ),
                                  ],
                                  const SizedBox(height: 18),
                                  const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.lock_outline_rounded, size: 14, color: muted),
                                      SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          "Your account keeps your preorders and details in one place.",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<Color> _heroGradient(CampaignPalette palette) => [
      palette.primary,
      for (var step = 1; step <= 4; step++) Color.lerp(palette.primary, palette.accent, 0.38 * step / 4)!,
    ];

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

double _worstContrast(Color ink, List<Color> backgrounds) => backgrounds.map((background) => _contrast(ink, background)).reduce(math.min);

/// Picks dark or light ink that clears the whole hero gradient, so an
/// owner-entered campaign palette can never make the title unreadable.
Color _bestInkOn(List<Color> backgrounds) => _worstContrast(paper, backgrounds) >= _worstContrast(ink, backgrounds) ? paper : ink;

Color _readableAccent(Color accent, List<Color> backgrounds, Color fallback) => _worstContrast(accent, backgrounds) >= 4.5 ? accent : fallback;

/// Focus, link and notice ink drawn on the fixed cream/paper surfaces rather
/// than the campaign surface. Falls back to the shop brand when a light
/// campaign colour would vanish on paper.
Color _accentOnPaper(CampaignPalette palette) {
  if (_contrast(palette.primary, paper) >= 4.5) return palette.primary;
  if (_contrast(palette.accent, paper) >= 4.5) return palette.accent;
  return brand;
}

class _AuthHero extends StatelessWidget {
  const _AuthHero({
    required this.colors,
    required this.heroInk,
    required this.heroAccent,
    required this.signup,
    required this.busy,
    required this.onBack,
  });

  final List<Color> colors;
  final Color heroInk;
  final Color heroAccent;
  final bool signup;
  final bool busy;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _HeroBackdropPainter(color: heroAccent)),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Material(
                        color: heroInk.withValues(alpha: 0.13),
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: IconButton(
                          onPressed: busy ? null : onBack,
                          tooltip: "Back",
                          style: IconButton.styleFrom(
                            foregroundColor: heroInk,
                            disabledForegroundColor: heroInk.withValues(alpha: 0.38),
                          ),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                      ),
                      const SizedBox(width: 6),
                      BrandMark(
                        size: 54,
                        backgroundColor: cream,
                        ringColor: heroAccent.withValues(alpha: 0.9),
                        ringWidth: 1.5,
                        shadows: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "MOTHER INDIA",
                              style: TextStyle(
                                color: heroAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 3.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              layoutBuilder: (currentChild, previousChildren) => Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previousChildren,
                                  if (currentChild != null) currentChild,
                                ],
                              ),
                              child: Text(
                                signup ? "Join the counter" : "Welcome to the counter",
                                key: ValueKey(signup),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: heroInk),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: heroInk.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: heroInk.withValues(alpha: 0.16)),
                    ),
                    child: Text(
                      "அம்மா வீட்டு ருசி · fresh sweets and hot bakery",
                      style: TextStyle(
                        color: heroInk.withValues(alpha: 0.92),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBackdropPainter extends CustomPainter {
  const _HeroBackdropPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final center = Offset(size.width + 8, -10);
    for (var i = 0; i < 4; i++) {
      ring.color = color.withValues(alpha: i.isEven ? 0.2 : 0.11);
      canvas.drawCircle(center, 72 + i * 40, ring);
    }
    final dot = Paint()..color = color.withValues(alpha: 0.22);
    for (var i = 0; i < 7; i++) {
      final angle = math.pi * 0.56 + i * math.pi * 0.085;
      canvas.drawCircle(center + Offset(math.cos(angle), math.sin(angle)) * 96, 2.2, dot);
    }
    final lower = Offset(-28, size.height + 12);
    ring.color = color.withValues(alpha: 0.14);
    canvas.drawCircle(lower, 76, ring);
    ring.color = color.withValues(alpha: 0.09);
    canvas.drawCircle(lower, 124, ring);
  }

  @override
  bool shouldRepaint(covariant _HeroBackdropPainter oldDelegate) => oldDelegate.color != color;
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.paperAccent, required this.child});

  final Color paperAccent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final inputTheme = base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: cream,
      labelStyle: const TextStyle(color: muted, fontSize: 14),
      floatingLabelStyle: TextStyle(color: paperAccent, fontSize: 13.5, fontWeight: FontWeight.w600),
      helperStyle: const TextStyle(color: muted, fontSize: 11.5),
      errorStyle: const TextStyle(color: brand, fontSize: 11.5),
      errorMaxLines: 2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
      disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: line.withValues(alpha: 0.6))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: paperAccent, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: brand)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: brand, width: 1.5)),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: line),
        boxShadow: [
          BoxShadow(color: ink.withValues(alpha: 0.06), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Theme(
        data: base.copyWith(inputDecorationTheme: inputTheme),
        child: child,
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({
    required this.palette,
    required this.selectedInk,
    required this.signup,
    required this.onChanged,
  });

  final CampaignPalette palette;
  final Color selectedInk;
  final bool signup;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final half = constraints.maxWidth / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                top: 0,
                bottom: 0,
                left: signup ? half : 0,
                width: half,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: enabled ? 1 : 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final entry in const [
                      (false, "Sign in", Icons.login_rounded),
                      (true, "Create account", Icons.person_add_alt_1_rounded),
                    ])
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: signup == entry.$1,
                          enabled: enabled,
                          // "tab" keeps the mode switch distinct from the "Sign in"
                          // submit button when navigating by accessible label.
                          label: "${entry.$2} tab",
                          child: GestureDetector(
                            onTap: enabled ? () => onChanged!(entry.$1) : null,
                            behavior: HitTestBehavior.opaque,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(entry.$3, size: 16, color: signup == entry.$1 ? selectedInk : muted),
                                    const SizedBox(width: 6),
                                    ExcludeSemantics(
                                      child: Text(
                                        entry.$2,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: signup == entry.$1 ? selectedInk : muted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider()),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            "or",
            style: TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5),
          ),
        ),
        Expanded(child: Divider()),
      ],
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey("auth-notice"),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        decoration: BoxDecoration(
          color: leaf.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: leaf.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.mark_email_read_outlined, color: leaf, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(message, style: const TextStyle(color: ink, fontSize: 12.5, height: 1.45)),
                ),
              ],
            ),
            if (actionLabel != null && onAction != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey("auth-notice-action"),
                  onPressed: onAction,
                  style: TextButton.styleFrom(foregroundColor: leaf),
                  child: Text(actionLabel!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey("auth-error"),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: brand.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: brand.withValues(alpha: 0.24)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline_rounded, color: brand, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, style: const TextStyle(color: brand, fontSize: 12.5, height: 1.45)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The four-colour Google mark, drawn so the button does not depend on an icon
/// font or a bundled asset.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark({this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _GoogleMarkPainter());
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * 0.38;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.26
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(rect, -0.35, 1.15, false, stroke..color = const Color(0xFF4285F4));
    canvas.drawArc(rect, 0.80, 1.35, false, stroke..color = const Color(0xFF34A853));
    canvas.drawArc(rect, 2.15, 1.40, false, stroke..color = const Color(0xFFFBBC05));
    canvas.drawArc(rect, 3.55, 1.45, false, stroke..color = const Color(0xFFEA4335));
    canvas.drawRect(
      Rect.fromLTWH(center.dx, center.dy - size.width * 0.10, radius + size.width * 0.13, size.width * 0.20),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Kept for callers that need the same mark elsewhere.
class GoogleMark extends StatelessWidget {
  const GoogleMark({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _GoogleMarkPainter()));
}
