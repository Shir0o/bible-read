import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../services/vibration_service.dart';
import '../theme/check_in_sky.dart';

enum CheckInTimeOfDay { dawn, day, dusk, night }

CheckInTimeOfDay getTimeOfDay([DateTime? d]) {
  final now = d ?? DateTime.now();
  final h = now.hour;
  if (h < 11) return CheckInTimeOfDay.dawn;
  if (h < 17) return CheckInTimeOfDay.day;
  if (h < 21) return CheckInTimeOfDay.dusk;
  return CheckInTimeOfDay.night;
}

/// Standalone full-screen Check-In page ("Did you read today?").
///
/// Features:
///  • Dynamic sky background based on time of day (dawn, day, dusk, night) with motion.
///  • Large interactive sun button that rises on tap.
///  • Sunrise-gold flood animation upon confirmation.
///  • "Thank you for being here" payoff view displaying season count.
class CheckInPage extends StatefulWidget {
  final bool readToday;
  final int seasonDays;
  final Future<void> Function()? onConfirmRead;
  final VoidCallback onClose;
  final DateTime Function()? dateProvider;
  final VibrationService vibrationService;
  final bool enableDriftAnimation;

  const CheckInPage({
    super.key,
    required this.readToday,
    this.seasonDays = 0,
    this.onConfirmRead,
    required this.onClose,
    this.dateProvider,
    this.vibrationService = const VibrationService(),
    this.enableDriftAnimation = true,
  });

  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage>
    with TickerProviderStateMixin {
  late bool _done;
  CheckInTimeOfDay _tod = CheckInTimeOfDay.day;
  late AnimationController _driftController;
  late AnimationController _floodController;
  late AnimationController _sunRiseController;
  late Animation<double> _floodScale;
  late Animation<double> _payoffOpacity;
  late Animation<Offset> _payoffSlide;
  late Animation<double> _sunFade;

  /// Re-checks the time of day so an open screen shifts its sky at the hour
  /// boundary instead of freezing the gradient from when it opened.
  Timer? _timeOfDayTimer;

  bool _isSaving = false;

  static const double _sunSize = 168.0;

  static const TextStyle _titleStyle = TextStyle(
    fontFamily: 'Hanken Grotesk',
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.2,
  );

  bool get _inTestEnvironment => WidgetsBinding.instance.runtimeType
      .toString()
      .toLowerCase()
      .contains('test');

  @override
  void initState() {
    super.initState();
    _done = widget.readToday;
    _tod = getTimeOfDay(widget.dateProvider?.call() ?? DateTime.now());

    // Ambient sky drift motion.
    _driftController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    );

    // Sun rise motion — springy, matching the design's `bottom .8s
    // cubic-bezier(.2,1.15,.3,1)` (a modest overshoot, not a rubber-band fling).
    _sunRiseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
      value: _done ? 1.0 : 0.0,
    );

    // Flood & payoff animation.
    _floodController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
      value: _done ? 1.0 : 0.0,
    );

    _floodScale = Tween<double>(begin: 0.0, end: 11.0).animate(
      CurvedAnimation(
        parent: _floodController,
        curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic),
      ),
    );

    _payoffOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _floodController,
        curve: const Interval(0.28, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _payoffSlide =
        Tween<Offset>(begin: const Offset(0, 0.025), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _floodController,
        curve: const Interval(0.28, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    // The sun button dissolves as it rises, so the "Thank you for being here"
    // payoff is a clean second screen — the "I READ" button is gone by then.
    _sunFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _sunRiseController,
        curve: const Interval(0.0, 0.25, curve: Curves.easeInCubic),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isTestEnv = _inTestEnvironment;

    if (!isTestEnv &&
        widget.enableDriftAnimation &&
        TickerMode.valuesOf(context).enabled) {
      if (!_driftController.isAnimating) {
        _driftController.repeat(reverse: true);
      }
    } else {
      _driftController.stop();
    }

    // Keep the time-of-day gradient live while the screen is open.
    if (!isTestEnv) {
      _timeOfDayTimer ??= Timer.periodic(const Duration(minutes: 1), (_) {
        final next =
            getTimeOfDay(widget.dateProvider?.call() ?? DateTime.now());
        if (next != _tod && mounted) {
          setState(() => _tod = next);
        }
      });
    }
  }

  @override
  void dispose() {
    _timeOfDayTimer?.cancel();
    _driftController.dispose();
    _sunRiseController.dispose();
    _floodController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    if (_done || _isSaving) return;

    widget.vibrationService.heavyImpact();

    setState(() {
      _done = true;
      _isSaving = true;
    });

    _sunRiseController.forward();
    _floodController.forward();

    try {
      if (widget.onConfirmRead != null) {
        await widget.onConfirmRead!();
      }
    } catch (_) {
      // Revert if saving fails
      if (mounted) {
        setState(() {
          _done = false;
          _isSaving = false;
        });
        _sunRiseController.reverse();
        _floodController.reverse();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  List<Color> _getSkyGradientColors(CheckInTimeOfDay tod) {
    switch (tod) {
      case CheckInTimeOfDay.dawn:
        return CheckInSky.dawn;
      case CheckInTimeOfDay.day:
        return CheckInSky.day;
      case CheckInTimeOfDay.dusk:
        return CheckInSky.dusk;
      case CheckInTimeOfDay.night:
        return CheckInSky.night;
    }
  }

  Color _textColorFor(CheckInTimeOfDay tod) {
    return tod == CheckInTimeOfDay.night ? CheckInSky.cream : CheckInSky.ink;
  }

  Color _sunBorderColorFor(CheckInTimeOfDay tod) {
    return tod == CheckInTimeOfDay.night
        ? CheckInSky.nightSunBorder
        : CheckInSky.ink;
  }

  @override
  Widget build(BuildContext context) {
    // Re-evaluate the time of day on every build so the sky always matches the
    // current hour (see also [_timeOfDayTimer] for boundary crossings while the
    // screen stays open).
    _tod = getTimeOfDay(widget.dateProvider?.call() ?? DateTime.now());
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Dark mode always uses the night sky regardless of the time of day.
    final tod = isDark ? CheckInTimeOfDay.night : _tod;
    final skyColors = _getSkyGradientColors(tod);
    final textColor = _textColorFor(tod);
    final sunBorderColor = _sunBorderColorFor(tod);

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final media = MediaQuery.of(context);
          final screenHeight = constraints.maxHeight;

          // The upper prompt is laid out from measured geometry rather than
          // fixed offsets, so the dismiss chevron, the question and the resting
          // sun never collide at small viewports or large text scales.
          const horizontalPadding = 32.0;
          const desiredTitleTop = 120.0;
          const desiredSunBottom = 190.0;
          const minSunBottom = 24.0;
          const titleSunGap = 24.0;
          const chevronTitleGap = 20.0;
          // SafeArea top inset + the 12dp gap + the 54dp dismiss button.
          const dismissAreaHeight = 12.0 + 54.0;
          final dismissBottom = media.padding.top + dismissAreaHeight;
          final minTitleTop = dismissBottom + chevronTitleGap;

          final titlePainter = TextPainter(
            text: TextSpan(
              text: context.l10n.checkInTitle,
              style: _titleStyle,
            ),
            textAlign: TextAlign.center,
            textDirection: Directionality.of(context),
            textScaler: media.textScaler,
          )..layout(
              maxWidth: math.max(
                0.0,
                constraints.maxWidth - horizontalPadding * 2,
              ),
            );
          final titleHeight = titlePainter.height;
          titlePainter.dispose();

          // Stay at the design position when there is room; otherwise lift the
          // question just enough to keep the sun's full clearance.
          final maxTitleTop = screenHeight -
              _sunSize -
              minSunBottom -
              titleSunGap -
              titleHeight;
          final titleTop = math.max(
            minTitleTop,
            math.min(desiredTitleTop, maxTitleTop),
          );

          // On compact heights the sun rests lower than its 190dp design
          // bottom, so the question keeps [titleSunGap] of clearance above it.
          final sunTop = titleTop + titleHeight + titleSunGap;
          final sunBottom = (screenHeight - _sunSize - sunTop)
              .clamp(0.0, desiredSunBottom)
              .toDouble();

          return Stack(
            children: [
              // 1. Sky background with gradient & drift motion
              AnimatedBuilder(
                animation: _driftController,
                builder: (context, child) {
                  final alignY = -0.5 + (_driftController.value * 0.3);
                  return Container(
                    key: const ValueKey('checkin_sky'),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(0, alignY),
                        end: Alignment(0, 1.0 + (alignY * 0.2)),
                        colors: skyColors,
                        stops: const [0.0, 0.38, 0.70, 1.0],
                      ),
                    ),
                  );
                },
              ),

              // 2. Radial gold flood animation when confirmed — anchored at the
              // button's horizon position (design `.ci-flood` at top: 60%).
              AnimatedBuilder(
                animation: _floodController,
                builder: (context, child) {
                  if (_floodScale.value <= 0.001) {
                    return const SizedBox.shrink();
                  }
                  return Align(
                    alignment: const Alignment(0, 0.2),
                    child: Transform.scale(
                      scale: _floodScale.value,
                      child: Container(
                        width: 140,
                        height: 140,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: isDark
                                ? CheckInSky.nightFlood
                                : CheckInSky.flood,
                            stops: const [0.0, 0.45, 1.0],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

              // 4. "Did you read today?" Title
              AnimatedPositioned(
                duration: const Duration(milliseconds: 400),
                top: _done ? 60.0 : titleTop,
                left: horizontalPadding,
                right: horizontalPadding,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: _done ? 0.0 : 1.0,
                  child: Text(
                    context.l10n.checkInTitle,
                    textAlign: TextAlign.center,
                    style: _titleStyle.copyWith(color: textColor),
                  ),
                ),
              ),

              // 5. Sun Button on Horizon
              AnimatedBuilder(
                animation: _sunRiseController,
                builder: (context, child) {
                  final progress = CurvedAnimation(
                    parent: _sunRiseController,
                    curve: Curves.easeOutBack,
                  ).value;
                  // Design: the sun rests on the horizon (bottom 190) and rises to
                  // bottom 500. Clamp the risen height so the sun never leaves the
                  // top of the screen on short viewports.
                  final risenBottom = math.max(
                    0.0,
                    math.min(500.0, screenHeight - _sunSize - 60),
                  );
                  final bottomOffset =
                      sunBottom + (progress * (risenBottom - sunBottom));

                  return Positioned(
                    bottom: bottomOffset,
                    left: 0,
                    right: 0,
                    child: FadeTransition(
                      key: const ValueKey('checkin_sun_fade'),
                      opacity: _sunFade,
                      child: Center(
                        child: GestureDetector(
                          onTap: _done ? null : _handleConfirm,
                          child: Container(
                            key: const ValueKey('checkin_sun'),
                            width: _sunSize,
                            height: _sunSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: sunBorderColor, width: 3.5),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: CheckInSky.sun,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: sunBorderColor,
                                  offset: const Offset(0, 8),
                                  blurRadius: 0,
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.check_rounded,
                                  size: 42,
                                  color: CheckInSky.ink,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.l10n.checkInIRead,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                    color: CheckInSky.ink,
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
              ),

              // 6. Payoff Content ("Thank you for being here" & Streak Count & Actions)
              if (_done)
                AnimatedBuilder(
                  animation: _floodController,
                  builder: (context, child) {
                    return SlideTransition(
                      position: _payoffSlide,
                      child: FadeTransition(
                        opacity: _payoffOpacity,
                        child: SafeArea(
                          child: Column(
                            children: [
                              // The affirmation/count block is centered in the
                              // space above the actions. The top padding keeps its
                              // vertical center on the design position while the
                              // actions are a sibling below, so the two can never
                              // overlap — the block scrolls if the text is enlarged.
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    32,
                                    52,
                                    32,
                                    0,
                                  ),
                                  child: Center(
                                    child: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${widget.seasonDays}',
                                            style: TextStyle(
                                              fontSize: 68,
                                              fontWeight: FontWeight.w900,
                                              color: isDark
                                                  ? CheckInSky.cream
                                                  : CheckInSky.ink,
                                              height: 1.0,
                                              letterSpacing: -1.5,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            context.l10n.checkInDaysShownUp(
                                              widget.seasonDays,
                                            ),
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                              color: isDark
                                                  ? CheckInSky.cream
                                                  : CheckInSky.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          Text(
                                            context.l10n.checkInThankYou,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontFamily: 'Spectral',
                                              fontSize: 21,
                                              fontWeight: FontWeight.w500,
                                              color: (isDark
                                                      ? CheckInSky.cream
                                                      : CheckInSky.ink)
                                                  .withValues(alpha: 0.88),
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // The two ways out stay pinned to the bottom
                              // (design `.ci-outs`), clear of the payoff text.
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  32,
                                  0,
                                  32,
                                  24,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 54,
                                  child: ElevatedButton(
                                    onPressed: widget.onClose,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isDark
                                          ? CheckInSky.warmNight
                                          : CheckInSky.ink,
                                      foregroundColor: isDark
                                          ? CheckInSky.ink
                                          : CheckInSky.cream,
                                      side: BorderSide(
                                        color: isDark
                                            ? CheckInSky.warmNight
                                            : CheckInSky.ink,
                                        width: 3,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      elevation: 0,
                                    ),
                                    child: Text(
                                      context.l10n.checkInDone,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.2,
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
                  },
                ),

              // Top dismiss button (chevron down)
              if (!_done)
                SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12.0),
                      child: Semantics(
                        button: true,
                        label: context.l10n.checkInDismiss,
                        child: IconButton(
                          onPressed: widget.onClose,
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 38,
                            color: textColor.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
