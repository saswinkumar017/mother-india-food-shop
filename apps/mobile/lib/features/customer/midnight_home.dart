import "dart:math" as math;

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/auth_service.dart";
import "../../core/cart.dart";
import "../../core/models.dart";
import "../../core/new_year_art.dart";
import "../../core/new_year_campaign.dart";
import "../../core/notifications.dart";
import "../../core/preferences.dart";
import "../../core/theme.dart";

/// Exact Midnight 2027 home hero, measured in reference pixels where one
/// design unit equals 1px on a 390px-wide phone. [u] scales the whole design.
class MidnightGreeting extends StatelessWidget {
  const MidnightGreeting({
    super.key,
    required this.u,
    required this.user,
    required this.onOpenNotifications,
  });

  final double u;
  final AuthUser? user;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final rawName = user?.name.trim() ?? "";
    final firstName =
        rawName.isEmpty ? "Friend" : rawName.split(RegExp(r"\s+")).first;
    return SizedBox(
      height: topInset + 419 * u,
      width: 390 * u,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.08),
                  radius: 0.92,
                  colors: const [
                    Color(0xFF4C111C),
                    Color(0xFF300E15),
                    Color(0xFF190B0E)
                  ],
                  stops: const [0, 0.49, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 208 * u,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.transparent,
                  Colors.black,
                  Colors.black,
                  Colors.transparent
                ],
                stops: [0, 0.23, 0.70, 0.99],
              ).createShader(bounds),
              child: ClipRect(
                child: Image.asset(
                  NewYearArt.night,
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.high,
                  semanticLabel:
                      "Mysore pak, laddus and jangiri on brass plates",
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: topInset,
            width: 390 * u,
            height: 353 * u,
            child: const IgnorePointer(
                child: CustomPaint(painter: _MidnightFireworksPainter())),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 37 * u,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xFF190D10), Color(0x00190D10)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: topInset,
            height: 67 * u,
            child: _GreetingHeader(
                u: u, user: user, onOpenNotifications: onOpenNotifications),
          ),
          Positioned(
            left: 0,
            top: topInset,
            width: 390 * u,
            height: 218 * u,
            child: IgnorePointer(
              child: Image.asset(NewYearArt.filigree,
                  fit: BoxFit.fill, filterQuality: FilterQuality.high),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: topInset + 67 * u + 0.21 * 37 * u,
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: "Happy "),
                  TextSpan(
                    text: "New",
                    style: TextStyle(
                      color: const Color(0xFFFFDB9C),
                      fontStyle: FontStyle.italic,
                      letterSpacing: 0.035 * 37 * u,
                    ),
                  ),
                  const TextSpan(text: " Year"),
                ],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: newYearDisplayFamily,
                fontSize: 37 * u,
                height: 1.2,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.042 * 37 * u,
                wordSpacing: 0.047 * 37 * u,
                color: const Color(0xFFFFEDD4),
                shadows: [
                  Shadow(
                      color: const Color(0xFF310812),
                      offset: Offset(0, 1 * u),
                      blurRadius: 5 * u),
                  Shadow(color: const Color(0xFF2A0B10), blurRadius: 12 * u),
                ],
              ),
            ),
          ),
          Positioned(
            left: (390 - 152.7554347826087) / 2 * u,
            top: topInset + 124 * u,
            width: 153 * u,
            height: 64.5 * u,
            child: Image.asset(NewYearArt.goldYear,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.high,
                semanticLabel: "2027"),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: topInset +
                67 * u +
                (0.21 * 37 + 37 * 1.2) * u +
                6.58 * 13.55 * u,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10 * u),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                        text: "$firstName, ",
                        style: const TextStyle(
                            color: Color(0xFFFFE29E),
                            fontWeight: FontWeight.w700)),
                    const TextSpan(
                        text:
                            "wishing you and your family\ngood health and many sweet moments."),
                  ],
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: newYearBodyFamily,
                  fontSize: 13.55 * u,
                  height: 1.38,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.001 * 13.55 * u,
                  color: const Color(0xFFFFE8D3),
                  shadows: [
                    Shadow(
                        color: const Color(0xFF20090F),
                        offset: Offset(0, 1 * u),
                        blurRadius: 5 * u),
                    Shadow(color: const Color(0xFF20090F), blurRadius: 6 * u),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader(
      {required this.u, required this.user, required this.onOpenNotifications});

  final double u;
  final AuthUser? user;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    const wordColor = Color(0xFFFEE2B4);
    final subSize = 0.396 * 22.7 * u;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF190B0E).withValues(alpha: 0.72),
            const Color(0xFF190B0E).withValues(alpha: 0.19),
            const Color(0xFF190B0E).withValues(alpha: 0),
          ],
          stops: const [0, 0.84, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 17 * u,
            right: 17 * u,
            bottom: 0,
            height: 1 * u,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFFFBC6F).withValues(alpha: 0),
                    const Color(0xFFFFBC6F).withValues(alpha: 0.24),
                    const Color(0xFFFCD695).withValues(alpha: 0.27),
                    const Color(0xFFFFBC6F).withValues(alpha: 0),
                  ],
                  stops: const [0, 0.4, 0.66, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20 * u, 2 * u, 20 * u, 0),
            child: Row(
              children: [
                _Logo(u: u),
                SizedBox(width: 11 * u),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Mother India",
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: newYearDisplayFamily,
                          fontSize: 22.7 * u,
                          height: 1,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.036 * 22.7 * u,
                          color: wordColor,
                        ),
                      ),
                      SizedBox(height: 0.68 * subSize),
                      Row(
                        children: [
                          Container(
                              width: 1.9 * subSize,
                              height: 0.8,
                              color: wordColor.withValues(alpha: 0.72)),
                          SizedBox(width: 0.85 * subSize),
                          Text(
                            "FOOD SHOP",
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: newYearBodyFamily,
                              fontSize: subSize,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.31 * subSize,
                              height: 1.1,
                              color: wordColor,
                            ),
                          ),
                          SizedBox(width: 0.85 * subSize),
                          Container(
                              width: 1.9 * subSize,
                              height: 0.8,
                              color: wordColor.withValues(alpha: 0.72)),
                        ],
                      ),
                    ],
                  ),
                ),
                _MidnightBell(u: u, onTap: onOpenNotifications),
                SizedBox(width: 21 * u),
                Container(
                  width: 36 * u,
                  height: 36 * u,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFE5B0), Color(0xFFDFAC6C)],
                    ),
                    border: Border.all(
                        color: const Color(0xFFFFE6BD), width: 1 * u),
                  ),
                  child: Text(
                    initialsOf(user?.name ?? "MI"),
                    style: TextStyle(
                      fontFamily: newYearBodyFamily,
                      fontSize: 13 * u,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: const Color(0xFF491F1C),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.u});
  final double u;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 39 * u,
      height: 39 * u,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: const Color(0xFFEBC486), spreadRadius: 1 * u)
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          NewYearArt.logo,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          semanticLabel: "Mother India Food Shop",
        ),
      ),
    );
  }
}

class _MidnightBell extends StatelessWidget {
  const _MidnightBell({required this.u, required this.onTap});
  final double u;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: notificationsController,
      builder: (context, _) {
        final count = notificationsController.unreadCount;
        final label =
            count > 0 ? "Notifications, $count unread" : "Notifications";
        return Semantics(
          button: true,
          label: label,
          child: Tooltip(
            message: "Notifications",
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(
                width: 24 * u,
                height: 42 * u,
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      NewYearIcon("bell",
                          size: 22 * u, color: const Color(0xFFFFF3DF)),
                      if (count > 0)
                        Positioned(
                          right: -4.8 * u,
                          top: -5.5 * u,
                          child: Container(
                            key: const Key("notification-bell-badge"),
                            height: 16 * u,
                            constraints: BoxConstraints(minWidth: 16 * u),
                            padding: EdgeInsets.symmetric(horizontal: 1 * u),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3CF92),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                    color: const Color(0xFF210D0D),
                                    spreadRadius: 1.4 * u)
                              ],
                            ),
                            child: Text(
                              count > 99 ? "99+" : "$count",
                              style: TextStyle(
                                fontFamily: newYearBodyFamily,
                                fontSize: 10 * u,
                                height: 1,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF3C1318),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Exact reference "Fresh through the day" card with live art switching.
class MidnightBatch extends StatefulWidget {
  const MidnightBatch({super.key, required this.u});
  final double u;

  @override
  State<MidnightBatch> createState() => _MidnightBatchState();
}

class _MidnightBatchState extends State<MidnightBatch> {
  static const _batches = [
    (
      art: "halwa",
      title: "Halwa on the stove",
      body: "The first pot is stirred before the shutters open.",
      time: "6 AM",
      icon: "time6"
    ),
    (
      art: "mysore",
      title: "Warm Mysore pak",
      body: "We cut the first tray into golden squares.",
      time: "9 AM",
      icon: "time9"
    ),
    (
      art: "puff",
      title: "Puffs from the oven",
      body: "Flaky veg puffs are ready just in time for tea.",
      time: "4 PM",
      icon: "time4"
    ),
    (
      art: "jangiri",
      title: "Evening jangiri",
      body: "The last spirals of the day go into warm syrup.",
      time: "7 PM",
      icon: "time7"
    ),
  ];

  int _active = 0;

  @override
  Widget build(BuildContext context) {
    final u = widget.u;
    final batch = _batches[_active];
    return Padding(
      padding: EdgeInsets.fromLTRB(16 * u, 0, 16 * u, 0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21 * u),
          gradient: const LinearGradient(
            begin: Alignment(-0.7, -0.7),
            end: Alignment(0.7, 0.7),
            colors: [
              Color(0xFFA56D42),
              Color(0xFF865239),
              Color(0xFF8D5B39),
              Color(0xFF61342C),
              Color(0xFF794739)
            ],
            stops: [0, 0.35, 0.55, 0.79, 1],
          ),
          boxShadow: [
            BoxShadow(
                color: const Color(0x4D0D0306),
                blurRadius: 24 * u,
                offset: Offset(0, 9 * u)),
          ],
        ),
        padding: EdgeInsets.all(1 * u),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20 * u),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-0.8, -0.6),
                end: Alignment(0.8, 0.6),
                colors: [
                  Color(0xFF571922),
                  Color(0xFF46141D),
                  Color(0xFF47171D)
                ],
                stops: [0, 0.62, 1],
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.92, -0.72),
                  radius: 1.15,
                  colors: [
                    const Color(0xFF893320).withValues(alpha: 0.54),
                    const Color(0x00893320)
                  ],
                  stops: const [0, 0.72],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    constraints: BoxConstraints(minHeight: 112 * u),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        Padding(
                          padding:
                              EdgeInsets.fromLTRB(16 * u, 16 * u, 16 * u, 0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  NewYearIcon("clock",
                                      size: 15.5 * u,
                                      color: const Color(0xFFFFD494)),
                                  SizedBox(width: 6 * u),
                                  Text(
                                    "FRESH THROUGH THE DAY",
                                    style: TextStyle(
                                      fontFamily: newYearBodyFamily,
                                      fontSize: 10 * u,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2 * u,
                                      height: 1.2,
                                      color: const Color(0xFFFFD494),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8 * u),
                              SizedBox(
                                width: 202 * u,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      batch.title,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: newYearDisplayFamily,
                                        fontSize: 23.5 * u,
                                        height: 1.18,
                                        fontWeight: FontWeight.w400,
                                        letterSpacing: -0.038 * 23.5 * u,
                                        color: const Color(0xFFFFF3DF),
                                      ),
                                    ),
                                    SizedBox(height: 0.38 * 12.8 * u),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                          maxWidth: 15 * 12.8 * u),
                                      child: Text(
                                        batch.body,
                                        style: TextStyle(
                                          fontFamily: newYearBodyFamily,
                                          fontSize: 12.8 * u,
                                          height: 1.36,
                                          letterSpacing: -0.005 * 12.8 * u,
                                          color: const Color(0xFFF2D3C3),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          right: 10 * u,
                          top: 2 * u,
                          width: 123 * u,
                          height: 110 * u,
                          child: IgnorePointer(
                              child: _DishArt(art: batch.art, u: u)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: EdgeInsets.fromLTRB(10 * u, 0, 10 * u, 10 * u),
                    padding: EdgeInsets.all(4 * u),
                    decoration: BoxDecoration(
                      color: const Color(0x96250A10),
                      borderRadius: BorderRadius.circular(13 * u),
                      border: Border.all(
                          color: const Color(0x38DB9B6F), width: 1 * u),
                    ),
                    child: Row(
                      children: [
                        for (var i = 0; i < _batches.length; i++)
                          Expanded(
                            child: _TimeButton(
                              u: u,
                              batch: _batches[i],
                              active: _active == i,
                              showLeftDivider:
                                  i > 0 && _active != i && _active != i - 1,
                              onTap: () => setState(() => _active = i),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.u,
    required this.batch,
    required this.active,
    required this.showLeftDivider,
    required this.onTap,
  });

  final double u;
  final ({
    String art,
    String title,
    String body,
    String time,
    String icon
  }) batch;
  final bool active;
  final bool showLeftDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = active ? const Color(0xFF4F1C0F) : const Color(0xFFF9DDC4);
    final height = math.max(34 * u, 34.0);
    return Semantics(
      button: true,
      selected: active,
      label: "${batch.time}, ${batch.title}",
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              height: height,
              decoration: BoxDecoration(
                gradient: active
                    ? const LinearGradient(
                        begin: Alignment(-0.6, -0.8),
                        end: Alignment(0.6, 0.8),
                        colors: [
                          Color(0xFFFFE6B1),
                          Color(0xFFF3C885),
                          Color(0xFFEFB876)
                        ],
                        stops: [0, 0.76, 1],
                      )
                    : null,
                borderRadius: BorderRadius.circular(10 * u),
                border: active
                    ? Border.all(color: const Color(0x66FFF2C9), width: 1 * u)
                    : null,
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: const Color(0x44070002),
                            blurRadius: 5 * u,
                            offset: Offset(0, 1 * u))
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NewYearIcon(batch.icon,
                      size: 17.5 * u,
                      color: active ? ink : const Color(0xFFE5AE75)),
                  SizedBox(width: 5 * u),
                  Text(
                    batch.time,
                    style: TextStyle(
                      fontFamily: newYearBodyFamily,
                      fontSize: 12.5 * u,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
            if (showLeftDivider)
              Positioned(
                left: 0,
                top: (height - 14 * u) / 2,
                width: 1 * u,
                height: 14 * u,
                child: const ColoredBox(color: Color(0x35EDB578)),
              ),
          ],
        ),
      ),
    );
  }
}

class _DishArt extends StatelessWidget {
  const _DishArt({required this.art, required this.u});
  final String art;
  final double u;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -9 * u,
          right: -9 * u,
          top: -3 * u,
          bottom: -2 * u,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 0.18),
                radius: 0.65,
                colors: [
                  const Color(0xFFD4642A).withValues(alpha: 0.5),
                  const Color(0x00D4642A)
                ],
                stops: const [0, 0.68],
              ),
            ),
          ),
        ),
        Positioned(
          top: -29 * u,
          right: -34 * u,
          width: 189 * u,
          height: 189 * u,
          child: Opacity(
            opacity: 0.22,
            child: Image.asset(
              NewYearArt.wheel,
              color: const Color(0xFFF6AE60),
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
        Positioned(
          left: 13 * u,
          bottom: 6 * u,
          child: Container(
            width: 97 * u,
            height: 11 * u,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(100),
              gradient: RadialGradient(
                radius: 0.72,
                colors: [const Color(0xCB190103), const Color(0x00190103)],
                stops: const [0.04, 0.71],
              ),
            ),
          ),
        ),
        Positioned(
          left: 7 * u,
          right: 7 * u,
          bottom: 7 * u,
          height: 96 * u,
          child: Center(
            child: Image.asset(
              NewYearArt.art(art),
              height: 96 * u,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
        Positioned(
            left: 14 * u,
            top: 24 * u,
            child: _Gleam(width: 8 * u, height: 10 * u)),
        Positioned(
            right: 5 * u,
            top: 38 * u,
            child: _Gleam(width: 5 * u, height: 7 * u)),
        Positioned(
            left: 30 * u,
            top: 12 * u,
            child: _Gleam(width: 4 * u, height: 6 * u)),
      ],
    );
  }
}

class _Gleam extends StatelessWidget {
  const _Gleam({required this.width, required this.height});
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(width, height), painter: _GleamPainter());
  }
}

class _GleamPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w * 0.63, h * 0.39)
      ..lineTo(w, h * 0.5)
      ..lineTo(w * 0.63, h * 0.61)
      ..lineTo(w * 0.5, h)
      ..lineTo(w * 0.37, h * 0.61)
      ..lineTo(0, h * 0.5)
      ..lineTo(w * 0.37, h * 0.39)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFDF9C));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Illustrated Menu / Basket / Visit shortcuts with the reference filigree
/// dividers and a live basket badge.
class MidnightQuickActions extends ConsumerWidget {
  const MidnightQuickActions({
    super.key,
    required this.u,
    required this.onOpenMenu,
    required this.onOpenBasket,
    required this.onOpenVisit,
  });

  final double u;
  final VoidCallback onOpenMenu;
  final VoidCallback onOpenBasket;
  final VoidCallback onOpenVisit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count =
        ref.watch(cartProvider).fold<int>(0, (sum, line) => sum + line.qty);
    return Padding(
      padding: EdgeInsets.fromLTRB(13 * u, 6 * u, 13 * u, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
              child: _QuickButton(
                  u: u,
                  art: "book",
                  height: 54,
                  label: "Menu",
                  onTap: onOpenMenu)),
          _QuickDivider(u: u),
          Expanded(
            child: _QuickButton(
              u: u,
              art: "bag",
              height: 56,
              label: "Basket",
              badgeCount: count,
              onTap: onOpenBasket,
            ),
          ),
          _QuickDivider(u: u),
          Expanded(
              child: _QuickButton(
                  u: u,
                  art: "shop",
                  height: 54,
                  label: "Visit",
                  onTap: onOpenVisit)),
        ],
      ),
    );
  }
}

class _QuickButton extends StatelessWidget {
  const _QuickButton({
    required this.u,
    required this.art,
    required this.height,
    required this.label,
    required this.onTap,
    this.badgeCount = 0,
  });

  final double u;
  final String art;
  final double height;
  final String label;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final semantics = badgeCount > 0 ? "$label, $badgeCount items" : label;
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 70 * u,
              height: 57 * u,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned(
                    left: -12 * u,
                    right: -12 * u,
                    top: -6 * u,
                    bottom: -6 * u,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          radius: 0.55,
                          colors: [
                            const Color(0xFFB04020).withValues(alpha: 0.25),
                            const Color(0x00B04020)
                          ],
                        ),
                      ),
                    ),
                  ),
                  Image.asset(NewYearArt.art(art),
                      height: height * u,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high),
                  if (badgeCount > 0)
                    Positioned(
                      right: 0,
                      top: -0.16 * 12 * u,
                      child: Container(
                        key: const Key("midnight-basket-badge"),
                        height: 12 * 1.65 * u,
                        constraints: BoxConstraints(minWidth: 12 * 1.65 * u),
                        padding:
                            EdgeInsets.symmetric(horizontal: 0.33 * 12 * u),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3CF92),
                          borderRadius: BorderRadius.circular(12 * u),
                          boxShadow: [
                            BoxShadow(
                                color: const Color(0xFF190D10),
                                spreadRadius: 2 * u)
                          ],
                        ),
                        child: Text(
                          badgeCount > 99 ? "99+" : "$badgeCount",
                          style: TextStyle(
                            fontFamily: newYearBodyFamily,
                            fontSize: 12 * u,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF401412),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: 6 * u),
            Text(
              label,
              style: TextStyle(
                fontFamily: newYearBodyFamily,
                fontSize: 13.5 * u,
                height: 1.25,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.005 * 13.5 * u,
                color: const Color(0xFFFFF3DF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickDivider extends StatelessWidget {
  const _QuickDivider({required this.u});
  final double u;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 1,
      height: 58 * u,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFFB4804D).withValues(alpha: 0),
                    const Color(0xFFB4804D).withValues(alpha: 0.5),
                    const Color(0xFFB4804D).withValues(alpha: 0.5),
                    const Color(0xFFB4804D).withValues(alpha: 0),
                  ],
                  stops: const [0, 0.42, 0.58, 1],
                ),
              ),
            ),
          ),
          Container(
            width: 11 * u,
            height: 11 * u,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: Color(0xFF190D10), shape: BoxShape.circle),
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                  width: 4 * u, height: 4 * u, color: const Color(0xFFCB955E)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Exact three-column "Today's picks" grid. The first three featured counter
/// items (the same Badam Butter Biscuit, Chocolate Fresh Cream Cake and Veg
/// Puffs as the reference) use the reference artwork crops.
class MidnightPicks extends ConsumerWidget {
  const MidnightPicks({
    super.key,
    required this.u,
    required this.menu,
    required this.prices,
    required this.onOpenMenu,
  });

  final double u;
  final MenuContent menu;
  final Map<String, int> prices;
  final VoidCallback onOpenMenu;

  static const _pickArt = ["biscuit", "cake", "puffs"];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featured = menu.products.where((p) => p.isFeatured).toList();
    final products = [
      ...featured,
      ...menu.products.where((p) => !p.isFeatured),
    ].take(3).toList();
    if (products.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(16 * u, 19 * u, 16 * u, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 1 * u),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: "Today's "),
                            const TextSpan(
                              text: "picks",
                              style: TextStyle(
                                  color: Color(0xFFFFDA9C),
                                  fontStyle: FontStyle.italic),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: newYearDisplayFamily,
                          fontSize: 26 * u,
                          height: 1.18,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.035 * 26 * u,
                          color: const Color(0xFFFFF3DF),
                        ),
                      ),
                      SizedBox(height: 4 * u),
                      Row(
                        children: [
                          NewYearIcon("leaf",
                              size: 14 * u, color: const Color(0xFFF7B66B)),
                          SizedBox(width: 4 * u),
                          Text(
                            "${menu.products.length} on the counter",
                            style: TextStyle(
                              fontFamily: newYearBodyFamily,
                              fontSize: 11.75 * u,
                              height: 1.2,
                              color: const Color(0xFFD7BCAE),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Semantics(
                  button: true,
                  label: "See all menu",
                  child: GestureDetector(
                    onTap: onOpenMenu,
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox(
                      height: 44,
                      child: Padding(
                        padding: EdgeInsets.only(left: 9 * u),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              "See all",
                              style: TextStyle(
                                fontFamily: newYearBodyFamily,
                                fontSize: 13 * u,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFF3CF92),
                              ),
                            ),
                            SizedBox(width: 6 * u),
                            NewYearIcon("arrow",
                                size: 17 * u, color: const Color(0xFFF3CF92)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12 * u),
          SizedBox(
            height: 178 * u,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) SizedBox(width: 9 * u),
                  Expanded(
                    child: i < products.length
                        ? _buildTile(context, ref, products[i], _pickArt[i])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(
      BuildContext context, WidgetRef ref, Product product, String art) {
    final price = prices[product.id] ?? product.pricePaise;
    final label = product.label(tamilEnabled.value);
    return _PickTile(
      u: u,
      product: product,
      label: label,
      priceLabel: _rupeeLabel(price),
      imageAsset: NewYearArt.pick(art),
      onOpen: onOpenMenu,
      onAdd: () => _addToCart(ref, product, price),
    );
  }

  static void _addToCart(WidgetRef ref, Product product, int price) {
    ref.read(cartProvider.notifier).update((state) {
      for (final line in state) {
        if (line.productId == product.id) {
          return [
            for (final item in state)
              if (item.productId == product.id)
                item.copyWith(qty: item.qty + 1)
              else
                item,
          ];
        }
      }
      return [
        ...state,
        CartLine(
          productId: product.id,
          name: product.name,
          pricePaise: price,
          imageUrl: product.imageUrl,
          qty: 1,
        ),
      ];
    });
  }

  static String _rupeeLabel(int paise) {
    if (paise % 100 == 0) return "₹${paise ~/ 100}";
    return formatPaise(paise);
  }
}

class _PickTile extends StatelessWidget {
  const _PickTile({
    required this.u,
    required this.product,
    required this.label,
    required this.priceLabel,
    required this.imageAsset,
    required this.onOpen,
    required this.onAdd,
  });

  final double u;
  final Product product;
  final String label;
  final String priceLabel;
  final String imageAsset;
  final VoidCallback onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final available = product.isAvailable;
    final plusSize = math.max(44 * u, 44.0);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16 * u),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF472325), Color(0xFF2F171B), Color(0xFF291518)],
          stops: [0, 0.77, 1],
        ),
        border: Border.all(color: const Color(0x38EBA675), width: 1),
        boxShadow: [
          BoxShadow(
              color: const Color(0x26080103),
              blurRadius: 8 * u,
              offset: Offset(0, 4 * u)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: onOpen,
            behavior: HitTestBehavior.opaque,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 92 * u,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(imageAsset,
                          fit: BoxFit.cover, filterQuality: FilterQuality.high),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xA62A0E11)],
                            stops: [0.79, 1],
                          ),
                        ),
                      ),
                      if (!available)
                        const ColoredBox(
                          color: Color(0x66000000),
                          child: Center(
                            child: Text(
                              "SOLD OUT",
                              style: TextStyle(
                                  fontFamily: newYearBodyFamily,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                  color: newYearCream),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  height: (0.68 * 12.4 + 2.56 * 12.4) * u,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        9.05 * u, 0.68 * 12.4 * u, 2.6 * u, 0),
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: newYearBodyFamily,
                        fontSize: 12.4 * u,
                        height: 1.28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.023 * 12.4 * u,
                        color: const Color(0xFFFFF3DF),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(10 * u, 0, 2 * u, 2 * u),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      priceLabel,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: newYearBodyFamily,
                        fontSize: 15 * u,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.015 * 15 * u,
                        color: const Color(0xFFFFD696),
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    enabled: available,
                    label: "Add $label to the basket",
                    child: GestureDetector(
                      onTap: available ? onAdd : null,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: plusSize,
                        height: plusSize,
                        child: Center(
                          child: Container(
                            width: 28 * u,
                            height: 28 * u,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFFFDFAA), Color(0xFFEDB876)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                    color: const Color(0x50130305),
                                    blurRadius: 6 * u,
                                    offset: Offset(0, 2 * u)),
                              ],
                            ),
                            child: CustomPaint(
                              painter: _PlusPainter(
                                arm: 12 * u,
                                thickness: math.max(1.65 * u, 1.5),
                                color: const Color(0xFF4D1718),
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
        ],
      ),
    );
  }
}

class _PlusPainter extends CustomPainter {
  const _PlusPainter(
      {required this.arm, required this.thickness, required this.color});
  final double arm;
  final double thickness;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round;
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawLine(
        Offset(c.dx - arm / 2, c.dy), Offset(c.dx + arm / 2, c.dy), paint);
    canvas.drawLine(
        Offset(c.dx, c.dy - arm / 2), Offset(c.dx, c.dy + arm / 2), paint);
  }

  @override
  bool shouldRepaint(covariant _PlusPainter oldDelegate) =>
      oldDelegate.arm != arm ||
      oldDelegate.thickness != thickness ||
      oldDelegate.color != color;
}

/// Static bloom of the reference canvas light show: gold fan bursts, warm
/// bokeh dust and glints behind the hero greeting.
class _MidnightFireworksPainter extends CustomPainter {
  const _MidnightFireworksPainter();

  static const _gold = [
    Color(0xFFFFD378),
    Color(0xFFFFF2BD),
    Color(0xFFFF9A28),
    Color(0xFFF96D17)
  ];
  static const _rose = [
    Color(0xFFFF9987),
    Color(0xFFFFE3AD),
    Color(0xFFFF4C4A),
    Color(0xFFFF392E)
  ];
  static const _pale = [
    Color(0xFFFBDFB8),
    Color(0xFFFFFBE0),
    Color(0xFFFF952F),
    Color(0xFFE48846)
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 390);
    _burst(canvas, 47, 146, 65, 44, _gold, 0.95, 1.0, 11);
    _burst(canvas, 344, 139, 69, 46, _gold, 0.9, 1.0, 23);
    _burst(canvas, 374, 72, 24, 18, _pale, 0.42, 0.55, 5);
    _burst(canvas, 16, 88, 20, 16, _rose, 0.34, 0.5, 7);
    _burst(canvas, 193, 72, 15, 14, _gold, 0.28, 0.5, 19);

    const bokeh = [
      (24.0, 250.0, 2.2),
      (34.0, 268.0, 1.3),
      (12.0, 224.0, 1.4),
      (372.0, 242.0, 2.6),
      (356.0, 266.0, 1.5),
      (382.0, 216.0, 1.2),
      (330.0, 86.0, 1.2),
      (26.0, 186.0, 1.0),
      (362.0, 184.0, 1.1),
      (45.0, 284.0, 1.0),
      (345.0, 292.0, 1.2),
      (386.0, 288.0, 0.9),
    ];
    for (final (x, y, r) in bokeh) {
      _glow(canvas, x, y, r * 6, const Color(0xFFFFB945), 0.5);
      canvas.drawCircle(Offset(x, y), r,
          Paint()..color = const Color(0xFFFFDB80).withValues(alpha: 0.8));
    }
    for (var i = 0; i < 70; i++) {
      final x = ((i * 37) % 389).toDouble() + 0.5;
      final y = 70.0 + ((i * 53) % 245);
      final a = 0.12 + (i % 5) * 0.055;
      final r = 0.35 + (i % 3) * 0.22;
      canvas.drawCircle(Offset(x, y), r,
          Paint()..color = const Color(0xFFFFC46C).withValues(alpha: a));
    }
    for (final (x, y, r) in const [
      (122.0, 118.0, 3.2),
      (155.0, 92.0, 2.2),
      (262.0, 128.0, 3.0),
      (290.0, 84.0, 2.0),
      (86.0, 86.0, 1.8),
      (324.0, 72.0, 2.3)
    ]) {
      _glint(canvas, x, y, r, 0.85);
    }
    canvas.restore();
  }

  void _glow(Canvas canvas, double x, double y, double radius, Color color,
      double alpha) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
      ).createShader(Rect.fromCircle(center: Offset(x, y), radius: radius));
    canvas.drawCircle(Offset(x, y), radius, paint);
  }

  void _glint(Canvas canvas, double x, double y, double r, double alpha) {
    _glow(canvas, x, y, r * 3.6, const Color(0xFFFF9A24), alpha * 0.5);
    final path = Path()
      ..moveTo(x, y - r * 2.4)
      ..quadraticBezierTo(x + r * 0.12, y - r * 0.12, x + r * 2.4, y)
      ..quadraticBezierTo(x + r * 0.12, y + r * 0.12, x, y + r * 2.4)
      ..quadraticBezierTo(x - r * 0.12, y + r * 0.12, x - r * 2.4, y)
      ..quadraticBezierTo(x - r * 0.12, y - r * 0.12, x, y - r * 2.4)
      ..close();
    canvas.drawPath(path,
        Paint()..color = const Color(0xFFFFF4C6).withValues(alpha: alpha));
    canvas.drawCircle(Offset(x, y), r * 0.45,
        Paint()..color = const Color(0xFFFFFEDC).withValues(alpha: alpha));
  }

  void _burst(Canvas canvas, double cx, double cy, double radius, int rays,
      List<Color> colors, double opacity, double scale, int seed) {
    _glow(canvas, cx, cy, radius * 1.15, colors[2], opacity * 0.34);
    _glow(canvas, cx, cy, radius * 0.42, colors[3], opacity * 0.42);
    for (var i = 0; i < rays; i++) {
      final t = i / rays;
      final angle = t * math.pi * 2 + math.sin(seed * 0.73 + i * 1.91) * 0.055;
      final spread =
          0.56 + 0.44 * (0.5 + 0.5 * math.sin(seed * 1.37 + i * 2.41));
      final len = radius * spread * scale;
      final inner = len * 0.30;
      final dx = math.cos(angle);
      final dy = math.sin(angle);
      final tipX = cx + dx * len;
      final tipY = cy + dy * len;
      final innerX = cx + dx * inner;
      final innerY = cy + dy * inner;
      final color = i % 9 == 0 ? _pale : colors;
      final tailPaint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.05
        ..shader = LinearGradient(
          colors: [
            color[2].withValues(alpha: opacity * 0.05),
            color[0].withValues(alpha: opacity * 0.72),
            color[1].withValues(alpha: opacity * 0.95),
          ],
        ).createShader(
            Rect.fromPoints(Offset(innerX, innerY), Offset(tipX, tipY)));
      canvas.drawLine(Offset(innerX, innerY), Offset(tipX, tipY), tailPaint);
      _glow(canvas, tipX, tipY, 4.2, color[2], opacity * 0.5);
      canvas.drawCircle(Offset(tipX, tipY), 0.85 + (i % 3) * 0.25,
          Paint()..color = color[1].withValues(alpha: opacity));
      if (i % 4 == 0) {
        _glint(canvas, cx + dx * len * 0.72, cy + dy * len * 0.72, 1.5,
            opacity * 0.65);
      }
    }
    for (var i = 0; i < 14; i++) {
      final angle = i * math.pi * 2 / 14 + seed * 0.4;
      final len = radius * (0.16 + 0.08 * math.sin(i * 2.3 + seed));
      final x = cx + math.cos(angle) * len;
      final y = cy + math.sin(angle) * len;
      canvas.drawCircle(Offset(x, y), 1.05,
          Paint()..color = colors[1].withValues(alpha: opacity * 0.75));
    }
  }

  @override
  bool shouldRepaint(covariant _MidnightFireworksPainter oldDelegate) => false;
}
