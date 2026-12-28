import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/bible_books.dart';
import '../../l10n/l10n.dart';
import '../../models/lap_coverage.dart';
import '../../models/read_through.dart';
import '../../pages/bible_progress_page.dart';
import '../../services/lap_progress_service.dart';
import '../../theme/app_theme.dart';
import '../skeleton.dart';
import '../skeleton_loader.dart';
import '../web_page_parts.dart';

/// The website's look at the whole Bible on Path: a small tile per book,
/// filled once it is read this time through.
class LibraryCard extends StatefulWidget {
  const LibraryCard({super.key, required this.firestore, required this.auth});

  final FirebaseFirestore firestore;
  final FirebaseAuth auth;

  @override
  State<LibraryCard> createState() => _LibraryCardState();
}

class _LibraryCardState extends State<LibraryCard> {
  late final String? _uid = widget.auth.currentUser?.uid;
  late final Stream<LapCoverage>? _laps = _uid == null
      ? null
      : LapProgressService(firestore: widget.firestore).watch(_uid);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WebSectionLabel(
          l10n.readThroughCardLibrary,
          trailing: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BibleProgressPage(
                  firestore: widget.firestore,
                  auth: widget.auth,
                ),
              ),
            ),
            child: Text(l10n.webOpenLibrary),
          ),
        ),
        StreamBuilder<LapCoverage>(
          stream: _laps,
          builder: (context, snapshot) {
            final lap = snapshot.data ?? LapCoverage.empty;
            return WebCard(
              padding: const EdgeInsets.all(AppSpacing.gap24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.gap16,
                    runSpacing: AppSpacing.gap8,
                    children: [
                      Text(
                        l10n.readThroughCardOldTestament,
                        style: webSerif(context, 19),
                      ),
                      const _Legend(),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.gap12),
                  SkeletonLoader(
                    loading: _laps != null && !snapshot.hasData,
                    skeleton: const Skeleton(height: 154),
                    child: _Tiles(ReadThroughScope.oldTestament, lap),
                  ),
                  const SizedBox(height: AppSpacing.gap24),
                  Text(
                    l10n.readThroughCardNewTestament,
                    style: webSerif(context, 19),
                  ),
                  const SizedBox(height: AppSpacing.gap12),
                  SkeletonLoader(
                    loading: _laps != null && !snapshot.hasData,
                    skeleton: const Skeleton(height: 114),
                    child: _Tiles(ReadThroughScope.newTestament, lap),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

enum _BookState { read, reading, notYet }

/// The tile colours for one state: fill, border and text.
({Color fill, Color? border, Color ink}) _look(
  BuildContext context,
  _BookState state,
) {
  final colorScheme = Theme.of(context).colorScheme;
  return switch (state) {
    _BookState.read => (
        fill: colorScheme.primary,
        border: null,
        ink: colorScheme.onPrimary,
      ),
    _BookState.reading => (
        fill: colorScheme.primaryContainer,
        border: colorScheme.primary,
        ink: colorScheme.onPrimaryContainer,
      ),
    _BookState.notYet => (
        fill: colorScheme.surfaceContainer,
        border: null,
        ink: colorScheme.onSurfaceVariant,
      ),
  };
}

String _label(AppLocalizations l10n, _BookState state) => switch (state) {
      _BookState.read => l10n.webBookRead,
      _BookState.reading => l10n.webBookReading,
      _BookState.notYet => l10n.webBookNotYet,
    };

class _Tiles extends StatelessWidget {
  const _Tiles(this.scope, this.lap);

  final ReadThroughScope scope;
  final LapCoverage lap;

  static const double _gap = AppSpacing.gap6;

  @override
  Widget build(BuildContext context) {
    final books = LapCoverage.booksOf(scope);
    final short = context.bibleShortNames
        .skip(scope == ReadThroughScope.oldTestament
            ? 0
            : LapCoverage.otBookCount)
        .toList();
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            ((constraints.maxWidth + _gap) / (50 * scale + _gap)).floor();
        final width =
            (constraints.maxWidth - _gap * (columns - 1)) / columns - 0.01;
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final (i, book) in books.indexed)
              _tile(context, book, short[i], width, 34 * scale),
          ],
        );
      },
    );
  }

  Widget _tile(
    BuildContext context,
    String book,
    String short,
    double width,
    double height,
  ) {
    final state = lap.isBookComplete(book)
        ? _BookState.read
        : (lap.forScope(scope)[book] ?? const {}).isNotEmpty
            ? _BookState.reading
            : _BookState.notYet;
    final look = _look(context, state);
    final name = '${context.bibleRef(book)}, ${_label(context.l10n, state)}';
    return Tooltip(
      message: name,
      excludeFromSemantics: true,
      child: Semantics(
        label: name,
        excludeSemantics: true,
        child: Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: look.fill,
            borderRadius: BorderRadius.circular(AppSpacing.rSmall),
            border: look.border == null
                ? null
                : Border.all(color: look.border!, width: 1.5),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              short,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: look.ink,
                    letterSpacing: 0,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: AppSpacing.gap16,
        runSpacing: AppSpacing.gap4,
        children: [
          for (final state in _BookState.values)
            WebLegendItem(
              fill: _look(context, state).fill,
              border: _look(context, state).border,
              label: _label(context.l10n, state),
            ),
        ],
      );
}
