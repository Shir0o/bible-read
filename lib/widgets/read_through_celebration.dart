import 'dart:async';

import 'package:flutter/material.dart';
import 'package:bible_read/l10n/bible_books.dart';
import 'package:bible_read/l10n/l10n.dart';
import 'package:intl/intl.dart';

import '../models/read_through.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'today_web.dart';

/// The full-screen moment shown when a user finishes a testament.
///
/// One celebration per marking, however many read-throughs that marking
/// completed: finishing the New Testament can also close a whole-Bible pair,
/// and two full-screen animations back to back would be a dismiss-chore at the
/// exact moment the app wants to feel generous.
///
/// The whole-Bible half carries its own explanation, because the count moving
/// at the moment the user finished a *testament* reads as a bug otherwise.
class ReadThroughCelebration extends StatefulWidget {
  /// Every record this marking produced, testament first.
  final List<ReadThrough> completed;

  /// How many times the user has now finished each scope.
  final ReadThroughCounts counts;

  final VoidCallback onDismiss;
  final VibrationService vibrationService;

  const ReadThroughCelebration({
    super.key,
    required this.completed,
    required this.counts,
    required this.onDismiss,
    this.vibrationService = const VibrationService(),
  });

  /// The testament record that triggered this celebration.
  ReadThrough get testament => completed.firstWhere(
        (r) => r.scope != ReadThroughScope.wholeBible,
        orElse: () => completed.first,
      );

  /// The whole-Bible record this marking closed, when it closed one.
  ReadThrough? get wholeBible {
    for (final row in completed) {
      if (row.scope == ReadThroughScope.wholeBible) return row;
    }
    return null;
  }

  @override
  State<ReadThroughCelebration> createState() => _ReadThroughCelebrationState();
}

class _ReadThroughCelebrationState extends State<ReadThroughCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    unawaited(widget.vibrationService.mediumImpact());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// A staggered fade-and-rise, [order] steps into the sequence.
  Widget _step(int order, Widget child) {
    final start = (order * 0.14).clamp(0.0, 0.8);
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, (start + 0.45).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (context, _) => Opacity(
        opacity: curve.value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - curve.value)),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final testament = widget.testament;
    final bible = widget.wholeBible;

    // The celebration keeps the app's night palette in both themes: the moment
    // should feel set apart from the everyday warm-paper screens.
    const ground = Color(0xFF16121D);
    const ink = Color(0xFFECE7F3);
    const dim = Color(0xFFA39CB3);
    const gold = Color(0xFFE1B488);
    final l10n = context.l10n;

    return Material(
      color: ground,
      child: Semantics(
        label: l10n.readThroughSemanticsLabel(
          _scopeLabel(l10n, testament.scope),
          _ordinal(l10n, testament.lapNumber),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -150,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 620,
                  height: 620,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Color(0x33FFC24D),
                        Color(0x1AC6B4EC),
                        Color(0x0016121D),
                      ],
                      stops: [0.0, 0.42, 0.7],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 34),
                child: Column(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _step(0, const _CelebrationMark()),
                          const SizedBox(height: 22),
                          _step(
                            1,
                            Column(
                              children: [
                                Text(
                                  l10n.readThroughLapEyebrow(
                                    _scopeLabel(l10n, testament.scope)
                                        .toUpperCase(),
                                    testament.lapNumber,
                                  ),
                                  style: const TextStyle(
                                    fontFamily: AppTheme.fontUi,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.6,
                                    color: gold,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _headline(l10n, testament),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: AppTheme.fontSerif,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: -0.5,
                                    height: 1.15,
                                    color: ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (bible != null) ...[
                            const SizedBox(height: 22),
                            _step(2, _WholeBibleBand(counts: widget.counts)),
                          ] else ...[
                            const SizedBox(height: 12),
                            _step(
                              2,
                              Text(
                                _soloFooter(l10n, widget.counts, testament),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: AppTheme.fontUi,
                                  fontSize: 15,
                                  height: 1.5,
                                  color: dim,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    _step(
                      4,
                      Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: AppSpacing.buttonHeight,
                            child: FilledButton(
                              onPressed: widget.onDismiss,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFC6B4EC),
                                foregroundColor: const Color(0xFF22153D),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.rButton,
                                  ),
                                ),
                              ),
                              child: Text(l10n.readThroughKeepIt),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The website's celebration: the words beside the testament's books, which
  /// fill in one after the other.
  Widget _buildWeb(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final screen = Breakpoints.of(context);
    final phone = screen == ScreenSize.phone;
    final laptop = screen == ScreenSize.laptop;
    final testament = widget.testament;
    final bible = widget.wholeBible;
    final dim = colorScheme.onSurfaceVariant;

    final finished = l10n.webFinishedOn(
      DateFormat.MMMMEEEEd(locale?.toString()).format(testament.completedAt),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.webFinishedLap(
            _scopeLabel(l10n, testament.scope),
            testament.lapNumber,
          ),
          style: webText(
            context,
            14,
            weight: FontWeight.w700,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            _headline(l10n, testament).replaceAll('\n', ' '),
            // Already display-sized, so it grows less than the rest.
            textScaler:
                MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
            style: webSerifText(
              context,
              phone ? 44 : 68,
              height: 1.06,
              letterSpacing: -1,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          bible != null
              ? finished
              : '$finished ${_soloFooter(l10n, widget.counts, testament)}',
          style: webText(context, 17, height: 1.5, color: dim),
        ),
        if (bible != null) ...[
          const SizedBox(height: AppSpacing.gap24),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.gap20),
            decoration: BoxDecoration(
              color: appColors.accentSoft,
              borderRadius: BorderRadius.circular(AppSpacing.rCard),
              border: Border.all(
                color: colorScheme.tertiary.withValues(alpha: 0.18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.gap6,
              children: [
                Text(
                  l10n.readThroughWholeBibleEyebrow(
                    _ordinal(l10n, widget.counts.wholeBible).toUpperCase(),
                  ),
                  style: webText(
                    context,
                    13,
                    weight: FontWeight.w700,
                    color: colorScheme.onTertiaryContainer,
                  ),
                ),
                Text(
                  l10n.readThroughPairedOff,
                  style: webSerifText(context, 20),
                ),
                Text(
                  l10n.readThroughTally(
                    widget.counts.newTestament,
                    widget.counts.oldTestament,
                    widget.counts.wholeBible,
                  ),
                  style: webText(context, 15, height: 1.45, color: dim),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    final books = _FinishedBooks(
      oldTestament: testament.scope == ReadThroughScope.oldTestament,
    );
    final keep = WebButton(
      label: l10n.readThroughKeepIt,
      onPressed: widget.onDismiss,
    );

    return Material(
      color: colorScheme.surface,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: Padding(
                  padding: phone
                      ? const EdgeInsets.symmetric(horizontal: 20, vertical: 48)
                      : const EdgeInsets.symmetric(
                          horizontal: 56,
                          vertical: 64,
                        ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1160),
                    child: laptop
                        ? Row(
                            spacing: 72,
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    words,
                                    const SizedBox(height: 32),
                                    SizedBox(width: 240, child: keep),
                                  ],
                                ),
                              ),
                              Expanded(child: books),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              words,
                              const SizedBox(height: 32),
                              books,
                              const SizedBox(height: 36),
                              Center(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 420),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: keep,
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
        ),
      ),
    );
  }

  static String _headline(AppLocalizations l10n, ReadThrough testament) {
    final what = testament.scope == ReadThroughScope.oldTestament
        ? l10n.readThroughTheOldTestament
        : l10n.readThroughTheNewTestament;
    const lapKeys = [
      'first',
      'second',
      'third',
      'fourth',
      'fifth',
      'sixth',
      'seventh',
      'eighth',
      'ninth',
      'tenth',
    ];
    final lap = testament.lapNumber;
    final lapKey = lap >= 1 && lap <= 10 ? lapKeys[lap - 1] : 'other';
    return l10n.readThroughHeadline(what, lapKey, lap);
  }

  static String _soloFooter(
    AppLocalizations l10n,
    ReadThroughCounts counts,
    ReadThrough testament,
  ) {
    final other = testament.scope == ReadThroughScope.oldTestament
        ? ReadThroughScope.newTestament
        : ReadThroughScope.oldTestament;
    final behind = counts.forScope(testament.scope) - counts.forScope(other);
    if (behind <= 0) return l10n.readThroughOneMoreTime;
    return l10n.readThroughSoloFooter(behind, _scopeLabel(l10n, other));
  }
}

/// Display name for a read-through [scope].
String _scopeLabel(AppLocalizations l10n, ReadThroughScope scope) =>
    switch (scope) {
      ReadThroughScope.oldTestament => l10n.readThroughScopeOldTestament,
      ReadThroughScope.newTestament => l10n.readThroughScopeNewTestament,
      ReadThroughScope.wholeBible => l10n.readThroughScopeWholeBible,
    };

/// A localized ordinal ("1st", "2nd" in English; "1.ª" in Spanish).
String _ordinal(AppLocalizations l10n, int n) {
  final String suffix;
  if (n <= 0) {
    suffix = 'none';
  } else if (n % 100 >= 11 && n % 100 <= 13) {
    suffix = 'th';
  } else {
    suffix = switch (n % 10) {
      1 => 'st',
      2 => 'nd',
      3 => 'rd',
      _ => 'th',
    };
  }
  return l10n.readThroughOrdinal(n, suffix);
}

/// The gold sun disc with a check — the app's own mark, at celebration scale.
class _CelebrationMark extends StatelessWidget {
  const _CelebrationMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 104,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF2A2438), width: 2),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE9A8), Color(0xFFFFC24D)],
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x4DFFC24D), blurRadius: 40),
        ],
      ),
      child: const Icon(
        Icons.check_rounded,
        size: 52,
        color: Color(0xFF2A2438),
      ),
    );
  }
}

/// Explains why the whole-Bible count moved when a *testament* was finished.
class _WholeBibleBand extends StatelessWidget {
  final ReadThroughCounts counts;

  const _WholeBibleBand({required this.counts});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: const Color(0x29E1B488),
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(color: const Color(0x57E1B488)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.readThroughWholeBibleEyebrow(
              _ordinal(context.l10n, counts.wholeBible).toUpperCase(),
            ),
            style: const TextStyle(
              fontFamily: AppTheme.fontUi,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: Color(0xFFE1B488),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.readThroughPairedOff,
            style: const TextStyle(
              fontFamily: AppTheme.fontSerif,
              fontSize: 19,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.2,
              height: 1.35,
              color: Color(0xFFF5E0CC),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.readThroughTally(
              counts.newTestament,
              counts.oldTestament,
              counts.wholeBible,
            ),
            style: const TextStyle(
              fontFamily: AppTheme.fontUi,
              fontSize: 14,
              height: 1.45,
              color: Color(0xFFA39CB3),
            ),
          ),
        ],
      ),
    );
  }
}

/// A tile for each book of the testament, filled in one after the other.
class _FinishedBooks extends StatelessWidget {
  const _FinishedBooks({required this.oldTestament});

  final bool oldTestament;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final phone = Breakpoints.of(context) == ScreenSize.phone;
    final columns = phone ? 4 : 6;
    final gap = phone ? AppSpacing.gap8 : AppSpacing.gap12;
    final names = shortBookNames(
      Localizations.maybeLocaleOf(context)?.languageCode,
      oldTestament: oldTestament,
    );
    // The last tile starts 200 + 45 ms per book in and takes 500 ms.
    final length = 700 + 45 * names.length;

    Widget tile(int index, double ms) {
      final fill =
          Curves.ease.transform(((ms - 200 - 45 * index) / 500).clamp(0, 1));
      return Container(
        height: phone ? 46 : 68,
        decoration: BoxDecoration(
          color: Color.lerp(
            colorScheme.surfaceContainerHighest,
            colorScheme.primary,
            fill,
          ),
          borderRadius: BorderRadius.circular(AppSpacing.rChip),
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap4),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            names[index],
            style: webText(
              context,
              phone ? 14 : 16,
              weight: FontWeight.w600,
              color: Color.lerp(
                colorScheme.onSurfaceVariant,
                colorScheme.onPrimary,
                fill,
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      image: true,
      label: context.l10n.webFinishedBooks(oldTestament ? 'old' : 'new'),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: length.toDouble()),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Duration(milliseconds: length),
        builder: (context, ms, _) => Column(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            for (var row = 0; row < names.length; row += columns)
              Row(
                spacing: gap,
                children: [
                  for (var i = row; i < row + columns; i++)
                    Expanded(
                      child: i < names.length
                          ? tile(i, ms)
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
