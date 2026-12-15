import "package:flutter/material.dart";

import "../../core/auth_service.dart";
import "../../core/theme.dart";

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> with SingleTickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();

  bool _signup = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _intro.dispose();
    super.dispose();
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await authService.signInWithGoogle();
    } catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      if (_signup) {
        final signedIn = await authService.signUp(email: _email.text, password: _password.text, name: _name.text);
        if (!signedIn && mounted) {
          setState(() => _notice =
              "Account created. Check ${_email.text.trim()} to confirm it, then sign in. The counter approves regular access after that.");
        }
      } else {
        await authService.signIn(email: _email.text, password: _password.text);
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains("@")) {
      setState(() => _error = "Enter your email first, then tap Forgot password.");
      return;
    }
    try {
      await authService.resetPassword(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Reset link sent to $email")));
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    }
  }

  String _friendly(Object error) {
    if (error is AuthFailure) return error.message;
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _intro, curve: Curves.easeOutCubic);
    return Scaffold(
      backgroundColor: cream,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [maroon, brand], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      onPressed: _busy ? null : widget.onBack,
                      icon: const Icon(Icons.arrow_back_rounded, color: cream),
                      tooltip: "Back",
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            padding: const EdgeInsets.all(7),
                            decoration: const BoxDecoration(color: cream, shape: BoxShape.circle),
                            child: Image.asset("assets/logo.png", fit: BoxFit.contain),
                          ),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("MOTHER INDIA", style: TextStyle(color: marigold, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 3.2)),
                              const SizedBox(height: 4),
                              Text("Welcome to the counter", style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: cream)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Padding(
                      padding: EdgeInsets.only(left: 14),
                      child: Text("அம்மா வீட்டு ருசி · fresh sweets and hot bakery", style: TextStyle(color: Color(0xFFEBD9C6), fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: FadeTransition(
              opacity: fade,
              child: Container(
                transform: Matrix4.translationValues(0, -22, 0),
                decoration: const BoxDecoration(
                  color: cream,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 32),
                  child: AutofillGroup(
                    child: Form(
                      key: _form,
                      // Re-check a field as soon as the visitor edits it, so a
                      // corrected value stops showing the previous error.
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ModeToggle(
                            signup: _signup,
                            onChanged: (value) => setState(() {
                              _signup = value;
                              _error = null;
                              _notice = null;
                            }),
                          ),
                          const SizedBox(height: 22),
                          if (_signup) ...[
                            TextFormField(
                              // Stable keys keep Flutter from reusing the email or
                              // password field's element when the form switches,
                              // which mixed the typed values between fields.
                              key: const ValueKey("auth-name"),
                              controller: _name,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.name],
                              decoration: const InputDecoration(labelText: "Your name", prefixIcon: Icon(Icons.person_outline_rounded)),
                              validator: (value) => _signup && (value == null || value.trim().isEmpty) ? "Enter your name" : null,
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            key: const ValueKey("auth-email"),
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(labelText: "Email", prefixIcon: Icon(Icons.alternate_email_rounded)),
                            validator: (value) => value == null || !value.contains("@") ? "Enter a valid email" : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const ValueKey("auth-password"),
                            controller: _password,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            onFieldSubmitted: (_) => _busy ? null : _submit(),
                            decoration: InputDecoration(
                              labelText: "Password",
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                tooltip: _obscure ? "Show password" : "Hide password",
                              ),
                            ),
                            validator: (value) => value == null || value.length < 6 ? "At least 6 characters" : null,
                          ),
                          if (!_signup)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _busy ? null : _forgot,
                                child: const Text("Forgot password?", style: TextStyle(fontSize: 13)),
                              ),
                            )
                          else
                            const SizedBox(height: 10),
                          if (_notice != null) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: leaf.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: leaf.withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.mark_email_unread_outlined, color: leaf, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(_notice!, style: const TextStyle(color: ink, fontSize: 12.5, height: 1.45)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 6),
                            _ErrorBanner(message: _error!),
                          ],
                          const SizedBox(height: 10),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: paper))
                                : Text(_signup ? "Create my account" : "Sign in"),
                          ),
                          const SizedBox(height: 18),
                          const Row(
                            children: [
                              Expanded(child: Divider()),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text("or", style: TextStyle(color: muted, fontSize: 12)),
                              ),
                              Expanded(child: Divider()),
                            ],
                          ),
                          const SizedBox(height: 18),
                          OutlinedButton(
                            onPressed: _busy ? null : _google,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: paper,
                              minimumSize: const Size.fromHeight(54),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _GoogleMark(size: 20),
                                SizedBox(width: 10),
                                Text("Continue with Google"),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            "Your account keeps the privilege card, preorders and statements in one place.",
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.signup, required this.onChanged});

  final bool signup;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: Row(
        children: [
          for (final entry in const [(false, "Sign in"), (true, "Create account")])
            Expanded(
              child: Semantics(
                button: true,
                selected: signup == entry.$1,
                // "tab" keeps the mode switch distinct from the "Sign in"
                // submit button when navigating by accessible label.
                label: "${entry.$2} tab",
                child: GestureDetector(
                  onTap: () => onChanged(entry.$1),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: signup == entry.$1 ? maroon : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        entry.$2,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: signup == entry.$1 ? paper : muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: brand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: brand.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: brand, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(color: brand, fontSize: 13, height: 1.4))),
        ],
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
