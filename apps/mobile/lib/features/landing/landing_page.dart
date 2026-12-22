import "package:flutter/material.dart";
import "package:flutter/services.dart";

import "../../core/theme.dart";

/// The only screen a signed-out visitor sees. The owner's poster carries the
/// brand; one button opens sign-in. The app itself stays closed until
/// authentication finishes.
class LandingPage extends StatelessWidget {
  const LandingPage({super.key, required this.onEnter});

  final VoidCallback onEnter;

  static const poster = "assets/campaigns/christmas-launch.png";

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              poster,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const ColoredBox(color: maroon),
            ),
            // Keeps the button legible over the cake table.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.62, 1],
                  colors: [Colors.transparent, Color(0xCC430B12)],
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onEnter,
                      style: FilledButton.styleFrom(
                        backgroundColor: marigold,
                        foregroundColor: maroon,
                        minimumSize: const Size(0, 54),
                      ),
                      child: const Text("Step into the shop", style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
