import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../theme/check_in_sky.dart';

/// The website's check-in: a tear-off calendar. Pressing today's page tears it
/// off; it falls into today's place in the week and shows the days shown up
/// underneath. The apps use [CheckInPage].
class TearCheckInPage extends StatefulWidget {
  const TearCheckInPage({
    super.key,
    required this.date,
    required this.readToday,
    required this.totalDays,
    required this.readDates,
    required this.otherReaders,
    required this.onSetRead,
    required this.onClose,
  });

  /// Today.
  final DateTime date;
  final bool readToday;

  /// Days shown up so far, today included when [readToday].
  final int totalDays;
  final Set<DateTime> readDates;

  /// How many others in the reader's groups have read today.
  final int otherReaders;

  /// Checks in, or takes it back. Completes with whether that worked.
  final Future<bool> Function(bool read) onSetRead;
  final VoidCallback onClose;

  @override
  State<TearCheckInPage> createState() => _TearCheckInPageState();
}

class _TearCheckInPageState extends State<TearCheckInPage>
    with SingleTickerProviderStateMixin {
  static const _length = 1650;

  /// The whole change, from the tear to the page landing in the week.
  late final AnimationController _tear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _length),
  );
  late bool _read = widget.readToday;
  bool _hovered = false;
  bool _focused = false;

  final _padKey = GlobalKey();
  final _todayKey = GlobalKey();
  final _sheetFocus = FocusNode();
  final _doneFocus = FocusNode();

  /// Whether a key was used, so that a focus ring helps. Clicking or tapping
  /// moves the focus too, but shows no ring.
  bool _keys = false;

  /// Where the page falls to, from the middle of the calendar.
  Offset _fall = const Offset(0, 330);
  double _fallScale = 0.17;

  /// Writes go out one after the other, in the order they were asked for.
  Future<void> _writes = Future.value();

  @override
  void initState() {
    super.initState();
    if (_read) _tear.value = 1;
  }

  @override
  void dispose() {
    _tear.dispose();
    _sheetFocus.dispose();
    _doneFocus.dispose();
    super.dispose();
  }

  void _setRead(bool read) {
    if (_read == read) return;
    _show(read);
    _writes = _writes.then((_) async {
      final saved = await widget.onSetRead(read);
      if (!saved && mounted && _read == read) _show(!read);
    });
    unawaited(_writes);
  }

  void _show(bool read) {
    if (read) _aim();
    setState(() => _read = read);
    if (!read) {
      _tear.value = 0;
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _tear.value = 1;
    } else {
      _tear.forward(from: 0);
    }
    // The control in use goes away: hand its focus to the one that replaces it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (read ? _doneFocus : _sheetFocus).requestFocus();
    });
  }

  void _aim() {
    final pad = _padKey.currentContext?.findRenderObject() as RenderBox?;
    final slot = _todayKey.currentContext?.findRenderObject() as RenderBox?;
    if (pad == null || slot == null) return;
    Rect rect(RenderBox box) => Rect.fromPoints(
          box.localToGlobal(Offset.zero),
          box.localToGlobal(box.size.bottomRight(Offset.zero)),
        );
    _fall = rect(slot).center - rect(pad).center;
    _fallScale = rect(slot).width / rect(pad).width;
  }

  /// How far the part of the change between [from] and [to] ms has come.
  double _part(int from, int to, [Curve curve = Curves.ease]) =>
      Interval(from / _length, to / _length, curve: curve)
          .transform(_tear.value);

  @override
  Widget build(BuildContext context) {
    final screen = Breakpoints.of(context);
    final laptop = screen == ScreenSize.laptop;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: dark ? CheckInSky.night[1] : CheckInSky.tearOff,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
        },
        child: Focus(
          // Holds the focus at first, so that Escape works from the start.
          autofocus: true,
          skipTraversal: true,
          onKeyEvent: (_, __) {
            if (!_keys) setState(() => _keys = true);
            return KeyEventResult.ignored;
          },
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight,
                    minWidth: constraints.maxWidth,
                  ),
                  child: AnimatedBuilder(
                    animation: _tear,
                    builder: (context, _) => laptop
                        ? _buildSideBySide(context, constraints.maxWidth)
                        : _buildStacked(context, screen),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSideBySide(BuildContext context, double width) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 48),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildText(context, title: 76, detail: 20, centred: false),
                    const SizedBox(height: 44),
                    _buildWeek(context, const Size(66, 82), 27, 12),
                    const SizedBox(height: 28),
                    _buildActions(context, centred: false),
                  ],
                ),
              ),
            ),
            SizedBox(width: (width * 0.09).clamp(56, 140)),
            _buildPad(context, _PadSize.laptop),
          ],
        ),
      );

  Widget _buildStacked(BuildContext context, ScreenSize screen) {
    final phone = screen == ScreenSize.phone;
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(20, 44, 20, 14)
          : const EdgeInsets.fromLTRB(40, 72, 40, 28),
      // Built from the bottom up, so that the page falls in front of the week.
      child: Column(
        verticalDirection: VerticalDirection.up,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildActions(context, centred: true),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap8),
            child: phone
                ? _buildWeek(context, const Size(43, 54), 19, 6)
                : _buildWeek(context, const Size(72, 88), 28, 12),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: _buildPad(context, phone ? _PadSize.phone : _PadSize.tablet),
          ),
          _buildText(
            context,
            title: phone ? 36 : 60,
            detail: phone ? 16 : 19,
            centred: true,
          ),
        ],
      ),
    );
  }

  /// Shows [ask] until the page is torn off, then [done], in the same place.
  Widget _swap({
    required Widget ask,
    required Widget done,
    required Alignment alignment,
  }) {
    Widget layer(Widget child, bool visible, double opacity, double shift) =>
        ExcludeFocus(
          excluding: !visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: IgnorePointer(
              ignoring: !visible,
              child: Opacity(
                opacity: opacity,
                child: Transform.translate(
                  offset: Offset(0, shift),
                  child: child,
                ),
              ),
            ),
          ),
        );
    final out = _part(0, 350);
    final into = _part(700, 1050);
    return Stack(
      alignment: alignment,
      children: [
        layer(ask, !_read, 1 - out, -10 * out),
        layer(done, _read, into, 14 * (1 - into)),
      ],
    );
  }

  Widget _buildText(
    BuildContext context, {
    required double title,
    required double detail,
    required bool centred,
  }) {
    final l10n = context.l10n;
    Widget block(String heading, String line) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              centred ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                heading,
                textAlign: centred ? TextAlign.center : TextAlign.start,
                textScaler:
                    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                style: TextStyle(
                  fontFamily: AppTheme.fontUi,
                  fontSize: title,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1,
                  height: 1.05,
                  color: CheckInSky.cream,
                ),
              ),
            ),
            SizedBox(height: title > 60 ? 16 : (title > 36 ? 12 : 8)),
            Text(
              line,
              textAlign: centred ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontFamily: AppTheme.fontUi,
                fontSize: detail,
                letterSpacing: 0,
                height: 1.5,
                color: CheckInSky.cream,
              ),
            ),
          ],
        );
    final others = widget.otherReaders;
    return Semantics(
      liveRegion: true,
      child: _swap(
        alignment: centred ? Alignment.topCenter : Alignment.topLeft,
        ask: block(l10n.checkInTitle, l10n.webCheckInTearHint),
        done: block(
          l10n.checkInThankYou,
          l10n.webCheckInReaders(
            others,
            l10n.webCheckInCount('n$others', others),
          ),
        ),
      ),
    );
  }

  Widget _buildActions(BuildContext context, {required bool centred}) {
    final l10n = context.l10n;
    ButtonStyle style({required bool filled}) => ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(filled ? 150 : 44, 48)),
          // A computer would take 8 px off the height.
          visualDensity: VisualDensity.standard,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14),
          ),
          backgroundColor:
              filled ? const WidgetStatePropertyAll(CheckInSky.cream) : null,
          foregroundColor: WidgetStatePropertyAll(
            filled ? CheckInSky.ink : CheckInSky.cream,
          ),
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.pressed)
                ? (filled ? CheckInSky.ink : CheckInSky.cream)
                    .withValues(alpha: 0.12)
                : Colors.transparent,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => _keys && states.contains(WidgetState.focused)
                ? BorderSide(
                    color: filled ? CheckInSky.sun.last : CheckInSky.cream,
                    width: 3,
                  )
                : BorderSide.none,
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.rButton),
            ),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontFamily: AppTheme.fontUi,
              fontSize: 15,
              letterSpacing: 0,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
    return _swap(
      alignment: centred ? Alignment.center : Alignment.centerLeft,
      ask: Transform.translate(
        // Lines the words up with the text above, not the button's edge.
        offset: Offset(centred ? 0 : -14, 0),
        child: TextButton(
          onPressed: widget.onClose,
          style: style(filled: false),
          child: Text(l10n.webCheckInNotYet),
        ),
      ),
      done: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.gap8,
        children: [
          TextButton(
            focusNode: _doneFocus,
            onPressed: widget.onClose,
            style: style(filled: true),
            child: Text(l10n.checkInDone),
          ),
          TextButton(
            onPressed: () => _setRead(false),
            style: style(filled: false),
            child: Text(l10n.burstUndoUndo),
          ),
        ],
      ),
    );
  }

  /// Sunday to Saturday: a page for each day shown up.
  Widget _buildWeek(BuildContext context, Size size, double font, double gap) {
    final today = DateUtils.dateOnly(widget.date);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: context.l10n.webTodayThisWeek,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            for (var i = 0; i < 7; i++)
              _buildDay(
                context,
                DateTime(
                  today.year,
                  today.month,
                  today.day - today.weekday % 7 + i,
                ),
                size,
                font,
                tilt: const [-3, 2, -2, 3, -2, 2, -3][i] * math.pi / 180,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDay(
    BuildContext context,
    DateTime day,
    Size size,
    double font, {
    required double tilt,
  }) {
    final l10n = context.l10n;
    final today = DateUtils.isSameDay(day, widget.date);
    final shownUp = today
        ? _read
        : widget.readDates.any((date) => DateUtils.isSameDay(date, day));
    final name = DateFormat.MMMMd(
      Localizations.maybeLocaleOf(context)?.toString(),
    ).format(day);

    Widget number(Color color) => Center(
          child: Text(
            '${day.day}',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: AppTheme.fontSerif,
              fontSize: font,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        );
    Widget page(Color color) => Transform.rotate(
          angle: tilt,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(_corner),
              boxShadow: const [
                BoxShadow(
                  color: CheckInSky.pageShadow,
                  offset: Offset(0, 3),
                  blurRadius: 8,
                ),
              ],
            ),
            child: number(CheckInSky.paperInk),
          ),
        );

    final landing = _part(1200, _length, const Cubic(.2, 1.6, .4, 1));
    return Semantics(
      label: shownUp
          ? l10n.webCheckInDayShownUp(name)
          : today
              ? l10n.webCheckInDayToday(name)
              : name,
      excludeSemantics: true,
      child: SizedBox.fromSize(
        key: today ? _todayKey : null,
        size: size,
        child: today
            ? DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_corner),
                  border: Border.all(color: CheckInSky.flood[1], width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Opacity(
                    opacity: _part(1200, 1335),
                    child: Transform.scale(
                      scale: 1.35 - 0.35 * landing,
                      child: page(CheckInSky.flood[1]),
                    ),
                  ),
                ),
              )
            : shownUp
                ? page(CheckInSky.paper)
                : CustomPaint(
                    painter: const _DashedBorder(),
                    child: number(CheckInSky.cream),
                  ),
      ),
    );
  }

  Widget _buildPad(BuildContext context, _PadSize size) {
    final l10n = context.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toString();
    final total =
        widget.totalDays + (_read ? 1 : 0) - (widget.readToday ? 1 : 0);

    TextStyle day({Color? color, FontWeight weight = FontWeight.w700}) =>
        TextStyle(
          fontFamily: AppTheme.fontUi,
          fontSize: size.day,
          letterSpacing: 0,
          fontWeight: weight,
          color: color ?? CheckInSky.paperInk,
          height: 1.3,
        );
    TextStyle big(double fontSize, double spacing) => TextStyle(
          fontFamily: AppTheme.fontSerif,
          fontSize: fontSize,
          fontWeight: FontWeight.w500,
          letterSpacing: spacing,
          height: 0.86,
          color: CheckInSky.paperInk,
        );

    final shown = _part(550, 950);
    final grown = _part(550, 1250, const Cubic(.2, 1.5, .4, 1));
    final back = Opacity(
      opacity: shown,
      child: Transform.scale(
        scale: 0.86 + 0.14 * grown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  NumberFormat.decimalPattern(locale).format(total),
                  style: big(size.total, -4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(l10n.checkInDaysShownUp(total), style: day()),
          ],
        ),
      ),
    );

    final sheet = Padding(
      padding: size.padding,
      child: Column(
        children: [
          Text(
            toBeginningOfSentenceCase(
              DateFormat.EEEE(locale).format(widget.date),
            ),
            style: day(),
          ),
          Expanded(
            child: Center(
              child: Text('${widget.date.day}', style: big(size.big, size.gap)),
            ),
          ),
          Text(
            toBeginningOfSentenceCase(
              DateFormat.LLLL(locale).format(widget.date),
            ),
            style: day(color: CheckInSky.paperInkSoft, weight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Container(
            height: size.pill,
            decoration: BoxDecoration(
              color: CheckInSky.tearOff,
              borderRadius: BorderRadius.circular(size.pillRadius),
              // Outside the pill, with a gap, so it shows on the paper.
              boxShadow: !(_focused && _keys)
                  ? null
                  : const [
                      BoxShadow(color: CheckInSky.ink, spreadRadius: 6),
                      BoxShadow(color: CheckInSky.paper, spreadRadius: 3),
                    ],
            ),
            alignment: Alignment.center,
            child: Text(
              l10n.webCheckInIRead,
              style: day(color: Colors.white).copyWith(fontSize: size.label),
            ),
          ),
        ],
      ),
    );

    // Part of the picture: its text grows with the calendar, not on its own.
    return MediaQuery.withNoTextScaling(
      child: SizedBox.fromSize(
        key: _padKey,
        size: size.pad,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: CheckInSky.paper,
                borderRadius: BorderRadius.circular(_corner),
                boxShadow: [
                  BoxShadow(
                    color: CheckInSky.padShadow,
                    offset: Offset(0, 28),
                    blurRadius: 44,
                  ),
                  BoxShadow(
                    color: CheckInSky.paperEdges[1],
                    offset: Offset(0, 10),
                    spreadRadius: -2,
                  ),
                  BoxShadow(
                    color: CheckInSky.paperEdges[0],
                    offset: Offset(0, 5),
                    spreadRadius: -1,
                  ),
                ],
              ),
              child: ExcludeSemantics(excluding: !_read, child: back),
            ),
            const IgnorePointer(
              child: ClipPath(
                clipper: _TornEdge(above: true),
                child: ColoredBox(color: CheckInSky.paperStub),
              ),
            ),
            if (_tear.value < 1250 / _length)
              _buildSheet(context, size.pad, sheet),
            const Positioned(
              left: -10,
              right: -10,
              top: -14,
              height: 30,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: CheckInSky.ink,
                  borderRadius:
                      BorderRadius.all(Radius.circular(AppSpacing.rSmall)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheet(BuildContext context, Size pad, Widget sheet) {
    return IgnorePointer(
      ignoring: _read,
      child: ExcludeFocus(
        excluding: _read,
        child: ExcludeSemantics(
          excluding: _read,
          child: Semantics(
            button: true,
            label: context.l10n.webCheckInTearLabel,
            excludeSemantics: true,
            onTap: () => _setRead(true),
            child: FocusableActionDetector(
              focusNode: _sheetFocus,
              mouseCursor: SystemMouseCursors.click,
              onShowHoverHighlight: (value) => setState(() => _hovered = value),
              onShowFocusHighlight: (value) => setState(() => _focused = value),
              actions: {
                ActivateIntent: CallbackAction<ActivateIntent>(
                  onInvoke: (_) => _setRead(true),
                ),
              },
              child: GestureDetector(
                onTap: () => _setRead(true),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _hovered && !_read ? 1 : 0),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  builder: (context, lift, child) => Transform(
                    alignment: Alignment.center,
                    transform: _read ? _tearing() : _lifted(pad.height, lift),
                    child: child,
                  ),
                  child: ClipPath(
                    clipper: const _TornEdge(above: false),
                    child: ColoredBox(color: CheckInSky.paper, child: sheet),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Matrix4 get _perspective =>
      Matrix4.identity()..setEntry(3, 2, -1 / 1400);

  /// Bent back from its top edge under the pointer.
  Matrix4 _lifted(double height, double lift) => _perspective
    ..translateByDouble(0, -height / 2, 0, 1)
    ..rotateX(-9 * math.pi / 180 * lift)
    ..translateByDouble(0, height / 2, 0, 1);

  /// The page's way down: it bends, comes loose, then falls into the week.
  Matrix4 _tearing() {
    final ms = _tear.value * _length;
    double at(double from, double to, Curve curve) =>
        curve.transform(((ms - from) / (to - from)).clamp(0.0, 1.0));
    final bend = at(0, 275, Curves.easeOut);
    final loose = at(275, 500, Curves.easeIn);
    final fall = at(500, 1250, const Cubic(.5, 0, .2, 1));
    final offset = Offset.lerp(const Offset(-26, 34) * loose, _fall, fall)!;
    final turn = -1.5 * bend - 7.5 * loose + 7 * fall;
    final scale = 1 + (_fallScale - 1) * fall;
    return _perspective
      ..translateByDouble(offset.dx, offset.dy, 0, 1)
      ..rotateX(-34 * math.pi / 180 * bend * (1 - loose))
      ..rotateZ(turn * math.pi / 180)
      ..scaleByDouble(scale, scale, 1, 1);
  }
}

/// Paper corners, sharper than any control's.
const double _corner = 4;

/// The calendar's sizes in the three layouts.
enum _PadSize {
  phone(Size(272, 344), EdgeInsets.fromLTRB(20, 36, 20, 18), 172, -6, 120, 16,
      50, 17, 14),
  tablet(Size(420, 520), EdgeInsets.fromLTRB(28, 52, 28, 28), 270, -9, 180, 22,
      60, 20, 14),
  laptop(Size(440, 560), EdgeInsets.fromLTRB(32, 56, 32, 32), 290, -10, 190, 24,
      64, 21, 16);

  const _PadSize(
    this.pad,
    this.padding,
    this.big,
    this.gap,
    this.total,
    this.day,
    this.pill,
    this.label,
    this.pillRadius,
  );

  final Size pad;
  final EdgeInsets padding;

  /// The date, and its letter spacing.
  final double big;
  final double gap;

  /// The days shown up.
  final double total;

  /// The weekday and month.
  final double day;

  final double pill;
  final double label;
  final double pillRadius;
}

/// Cuts along the torn edge near the top of a page: keeps the strip above it
/// or the page below it.
class _TornEdge extends CustomClipper<Path> {
  const _TornEdge({required this.above});

  final bool above;

  @override
  Path getClip(Size size) {
    const teeth = [19.0, 26.0, 21.0, 25.0, 20.0, 27.0];
    final end = above ? 0.0 : size.height;
    final path = Path()..moveTo(0, end);
    for (var i = 0; i <= 40; i++) {
      path.lineTo(size.width * i / 40, teeth[i % teeth.length]);
    }
    return path
      ..lineTo(size.width, end)
      ..close();
  }

  @override
  bool shouldReclip(_TornEdge oldClipper) => oldClipper.above != above;
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = CheckInSky.cream.withValues(alpha: 0.6);
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          const Radius.circular(_corner),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 7.5) {
        canvas.drawPath(metric.extractPath(at, at + 4.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}
