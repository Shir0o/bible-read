import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';

import '../models/lap_coverage.dart';
import '../models/read_through.dart';
import '../services/coverage_ledger_service.dart';
import '../services/read_through_service.dart';
import '../services/reference_parser.dart';
import '../services/error_logger.dart';
import '../services/vibration_service.dart';
import '../widgets/dashed_border.dart';
import '../widgets/sub_header.dart';
import '../widgets/web_page_parts.dart';
import 'dart:async';

class BibleProgressPage extends StatefulWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final String? initialScrollToBook;
  final VibrationService vibrationService;
  final CoverageLedgerService? coverageLedgerService;

  const BibleProgressPage({
    super.key,
    required this.firestore,
    required this.auth,
    this.initialScrollToBook,
    this.vibrationService = const VibrationService(),
    this.coverageLedgerService,
  });

  @override
  State<BibleProgressPage> createState() => BibleProgressPageState();
}

class BibleProgressPageState extends State<BibleProgressPage> {
  late final CoverageLedgerService _coverageService;

  // Chapters read in the CURRENT lap — what the grid fills in.
  LapCoverage _lapCoverage = LapCoverage.empty;

  // Everything ever read, used only to mark books an earlier lap covered.
  Map<String, Set<int>> _currentData = {};

  ReadThroughCounts _counts = ReadThroughCounts.empty;
  bool _hasScrolled = false;

  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _bookKeys = {};

  static const List<MapEntry<String, List<String>>> _categories = [
    MapEntry('Pentateuch', [
      'Genesis',
      'Exodus',
      'Leviticus',
      'Numbers',
      'Deuteronomy',
    ]),
    MapEntry('History', [
      'Joshua',
      'Judges',
      'Ruth',
      '1 Samuel',
      '2 Samuel',
      '1 Kings',
      '2 Kings',
      '1 Chronicles',
      '2 Chronicles',
      'Ezra',
      'Nehemiah',
      'Esther',
    ]),
    MapEntry('Poetry', [
      'Job',
      'Psalm',
      'Proverbs',
      'Ecclesiastes',
      'Song of Songs',
    ]),
    MapEntry('Prophecy', [
      'Isaiah',
      'Jeremiah',
      'Lamentations',
      'Ezekiel',
      'Daniel',
      'Hosea',
      'Joel',
      'Amos',
      'Obadiah',
      'Jonah',
      'Micah',
      'Nahum',
      'Habakkuk',
      'Zephaniah',
      'Haggai',
      'Zechariah',
      'Malachi',
    ]),
    MapEntry('Gospels & Acts', ['Matthew', 'Mark', 'Luke', 'John', 'Acts']),
    MapEntry('Epistles', [
      'Romans',
      '1 Corinthians',
      '2 Corinthians',
      'Galatians',
      'Ephesians',
      'Philippians',
      'Colossians',
      '1 Thessalonians',
      '2 Thessalonians',
      '1 Timothy',
      '2 Timothy',
      'Titus',
      'Philemon',
      'Hebrews',
      'James',
      '1 Peter',
      '2 Peter',
      '1 John',
      '2 John',
      '3 John',
      'Jude',
    ]),
    MapEntry('Prophecy', ['Revelation']),
  ];

  /// Display name for a category key in [_categories].
  static String _categoryLabel(AppLocalizations l10n, String key) {
    switch (key) {
      case 'Pentateuch':
        return l10n.bibleProgressCategoryPentateuch;
      case 'History':
        return l10n.bibleProgressCategoryHistory;
      case 'Poetry':
        return l10n.bibleProgressCategoryPoetry;
      case 'Prophecy':
        return l10n.bibleProgressCategoryProphecy;
      case 'Gospels & Acts':
        return l10n.bibleProgressCategoryGospelsActs;
      case 'Epistles':
        return l10n.bibleProgressCategoryEpistles;
      default:
        return key;
    }
  }

  @override
  void initState() {
    super.initState();
    _coverageService = widget.coverageLedgerService ??
        CoverageLedgerService(firestore: widget.firestore);
    _loadData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final user = widget.auth.currentUser;
    if (user == null) {
      return;
    }

    try {
      final data = await _coverageService.completedChaptersByBook(user.uid);

      // Carry existing progress into the lap model the first time this user
      // sees a lap-scoped grid. Idempotent, and it matters here as well as in
      // ReadThroughHost: without it the whole library would render as
      // "earlier lap" for anyone whose lap state has not been written yet.
      if (!await _coverageService.isSeeded(user.uid)) {
        await _coverageService.seedFromLifetime(user.uid, data);
      }

      final results = await Future.wait([
        _coverageService.fetchLapCoverage(user.uid),
        _coverageService.fetchReadThroughs(user.uid),
      ]);
      final coverage = results[0] as LapCoverage;
      final ledger = results[1] as List<ReadThrough>;
      if (mounted) {
        setState(() {
          _currentData = data;
          _lapCoverage = coverage;
          _counts = ReadThroughService.countsFrom(ledger);
        });

        // Trigger scroll logic
        final String? targetBook = widget.initialScrollToBook ??
            (Breakpoints.web
                ? null // The website opens at the top, on the summary.
                : await _coverageService.getLastCheckedBook(user.uid));

        if (targetBook != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollToBook(targetBook);
          });
        }
      }
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }
  }

  void _scrollToBook(String book) {
    if (_hasScrolled) return;
    final key = _bookKeys[book];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        alignment: 0.5, // Center the item
      );
      _hasScrolled = true;
    }
  }

  /// What the grid fills in: chapters read in the *current* lap.
  Map<String, Set<int>> _getDisplayData() => {
        ..._lapCoverage.oldTestament,
        ..._lapCoverage.newTestament,
      };

  /// Whether a book was finished in an earlier lap. Those tiles stay visible,
  /// dashed, so starting a lap over never looks like losing progress.
  bool _readInEarlierLap(String book, Map<String, Set<int>> thisLap) {
    if (_isComplete(book, thisLap)) return false;
    return _isComplete(book, _currentData);
  }

  static bool _isComplete(String book, Map<String, Set<int>> data) {
    final total = ReferenceParser.chapterCount(book) ?? 0;
    if (total <= 0) return false;
    return (data[book] ?? const <int>{}).length >= total;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final completedData = _getDisplayData();

    var completedBooks = 0;
    for (final entry in _categories) {
      for (final book in entry.value) {
        if (_isComplete(book, completedData)) {
          completedBooks++;
        }
      }
    }

    if (Breakpoints.web) {
      return _buildWeb(context, completedData, completedBooks);
    }

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            SubHeader(
              title: context.l10n.bibleProgressTitle,
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: _LapBanner(
                      counts: _counts,
                      booksThisLap: completedBooks,
                    ),
                  ),
                  const SliverToBoxAdapter(child: _LapLegend()),
                  for (final entry in _categories) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpacing.gap16,
                            AppSpacing.gap24,
                            AppSpacing.gap16,
                            AppSpacing.gap12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: colorScheme.outlineVariant.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.gap8,
                              ),
                              child: Text(
                                _categoryLabel(context.l10n, entry.key)
                                    .toUpperCase(),
                                style: textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.0,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: colorScheme.outlineVariant.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gap16),
                      sliver: SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 9,
                          crossAxisSpacing: 9,
                          childAspectRatio: 1.35,
                        ),
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final book = entry.value[index];
                          final isCompleted = _isComplete(book, completedData);
                          final earlier =
                              _readInEarlierLap(book, completedData);

                          final key = _bookKeys.putIfAbsent(
                            book,
                            () => GlobalKey(),
                          );

                          return _BookGridItem(
                            key: key,
                            book: book,
                            isUnlocked: isCompleted,
                            readInEarlierLap: earlier,
                          );
                        }, childCount: entry.value.length),
                      ),
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.gap16,
                          AppSpacing.gap20, AppSpacing.gap16, 0),
                      child: Text(
                        context.l10n.bibleProgressBooksThisLap(completedBooks),
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.outline,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.gap32)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The website's page: a card per section of the Bible, the Old Testament
  /// beside the New on a laptop.
  Widget _buildWeb(
    BuildContext context,
    Map<String, Set<int>> thisLap,
    int completedBooks,
  ) {
    final l10n = context.l10n;
    final size = Breakpoints.of(context);

    Widget section(String title, List<String> books) => WebCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                spacing: AppSpacing.gap12,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: webSerif(context, 21)),
                    ),
                  ),
                  Text(
                    l10n.webCountOf(
                      books.where((b) => _isComplete(b, thisLap)).length,
                      books.length,
                    ),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap16),
              WebGrid(
                columns: switch (size) {
                  ScreenSize.phone => 2,
                  ScreenSize.tablet => 4,
                  ScreenSize.laptop => 3,
                },
                gap: AppSpacing.gap8,
                children: [
                  for (final book in books)
                    _WebBookTile(
                      key: _bookKeys.putIfAbsent(book, GlobalKey.new),
                      book: book,
                      read: (thisLap[book] ?? const {}).length,
                      readBefore: _readInEarlierLap(book, thisLap),
                    ),
                ],
              ),
            ],
          ),
        );

    final sections = [
      for (final entry in _categories.take(5))
        section(
          entry.key == 'Gospels & Acts'
              ? l10n.bookPickerSectionGospelsActs
              : _categoryLabel(l10n, entry.key),
          entry.value,
        ),
      // The letters and Revelation share a card.
      section(
        l10n.webLibraryEpistles,
        [for (final entry in _categories.skip(5)) ...entry.value],
      ),
    ];
    Widget column(Iterable<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing:
              size == ScreenSize.phone ? AppSpacing.gap16 : AppSpacing.gap24,
          children: children.toList(),
        );

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: WebSubPage(
        controller: _scrollController,
        backLabel: l10n.journeyTitle,
        title: l10n.readThroughCardLibrary,
        titleGap: AppSpacing.gap12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.gap24,
              runSpacing: AppSpacing.gap12,
              children: [
                Text(
                  _counts.wholeBible == 0
                      ? l10n.webLibraryFirstTime(completedBooks)
                      : l10n.webLibraryProgress(
                          _counts.wholeBible,
                          completedBooks,
                        ),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontSize: 16,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                Wrap(
                  spacing: AppSpacing.gap16,
                  runSpacing: AppSpacing.gap4,
                  children: [
                    for (final state in _WebBookLook.values)
                      if (state != _WebBookLook.notRead)
                        WebLegendItem(
                          fill: state.fill(context),
                          border: state.border(context),
                          label: switch (state) {
                            _WebBookLook.read => l10n.webLibraryReadThisTime,
                            _WebBookLook.reading => l10n.webLibraryReadingNow,
                            _ => l10n.webLibraryReadBefore,
                          },
                        ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gap20),
            if (size == ScreenSize.laptop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.gap24,
                children: [
                  Expanded(child: column(sections.take(4))),
                  Expanded(child: column(sections.skip(4))),
                ],
              )
            else
              column(sections),
          ],
        ),
      ),
    );
  }
}

/// How a book's tile looks on the website.
enum _WebBookLook {
  read,
  reading,
  readBefore,
  notRead;

  Color fill(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return switch (this) {
      read => colorScheme.primary,
      reading => colorScheme.primaryContainer,
      readBefore || notRead => colorScheme.surfaceContainer,
    };
  }

  Color? border(BuildContext context) => switch (this) {
        reading => Theme.of(context).colorScheme.primary,
        readBefore => AppColors.of(context).borderStrong,
        read || notRead => null,
      };

  Color ink(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return switch (this) {
      read => colorScheme.onPrimary,
      reading => colorScheme.onPrimaryContainer,
      readBefore || notRead => colorScheme.onSurfaceVariant,
    };
  }
}

class _WebBookTile extends StatelessWidget {
  const _WebBookTile({
    super.key,
    required this.book,
    required this.read,
    required this.readBefore,
  });

  final String book;

  /// Chapters read this time through.
  final int read;
  final bool readBefore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    final chapters = ReferenceParser.chapterCount(book) ?? 0;
    final look = read >= chapters
        ? _WebBookLook.read
        : read > 0
            ? _WebBookLook.reading
            : readBefore
                ? _WebBookLook.readBefore
                : _WebBookLook.notRead;
    final ink = look.ink(context);
    final name = context.bibleRef(book);
    final detail = switch (look) {
      _WebBookLook.read => l10n.webBookRead,
      _WebBookLook.reading => l10n.webCountOf(read, chapters),
      _ => l10n.bookPickerChapterCount(chapters),
    };

    return Semantics(
      label: readBefore
          ? '$name, $detail, ${l10n.webLibraryReadBefore}'
          : '$name, $detail',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap12,
          vertical: AppSpacing.gap8,
        ),
        decoration: BoxDecoration(
          color: look.fill(context),
          borderRadius: BorderRadius.circular(AppSpacing.rChip),
          border: Border.all(
            color: look.border(context) ?? look.fill(context),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: textTheme.labelLarge?.copyWith(color: ink)),
            Text(detail, style: textTheme.bodySmall?.copyWith(color: ink)),
          ],
        ),
      ),
    );
  }
}

class _BookGridItem extends StatelessWidget {
  final String book;

  /// Finished in the current lap.
  final bool isUnlocked;

  /// Finished in an earlier lap, but not yet in this one.
  final bool readInEarlierLap;

  const _BookGridItem({
    super.key,
    required this.book,
    required this.isUnlocked,
    this.readInEarlierLap = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);

    final Color background = isUnlocked
        ? appColors.primarySoft
        : readInEarlierLap
            ? colorScheme.surfaceContainer
            : colorScheme.surfaceContainer;
    final Color ink = isUnlocked
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant.withValues(
            alpha: readInEarlierLap ? 0.75 : 1.0,
          );

    final l10n = context.l10n;
    final String status = isUnlocked
        ? l10n.bibleProgressReadThisLap
        : readInEarlierLap
            ? l10n.bibleProgressReadEarlierLap
            : l10n.bibleProgressNotReadYet;
    final String bookName = context.bibleRef(book);

    Widget tile = Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap8, vertical: AppSpacing.gap12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        // An earlier lap gets its border painted dashed on top instead.
        border: readInEarlierLap
            ? null
            : Border.all(
                color: isUnlocked ? appColors.primaryLine : appColors.border,
              ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.menu_book_rounded,
            size: 18,
            color: isUnlocked
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant.withValues(
                    alpha: readInEarlierLap ? 0.55 : 0.7,
                  ),
          ),
          const SizedBox(height: AppSpacing.gap8),
          Text(
            bookName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
          ),
        ],
      ),
    );

    if (readInEarlierLap) {
      tile = CustomPaint(
        foregroundPainter: DashedRoundedBorderPainter(
          color: appColors.borderStrong,
        ),
        child: tile,
      );
    }

    return RepaintBoundary(
      child: Tooltip(
        message: '$bookName ($status)',
        child: Semantics(
          label: '$bookName, $status',
          excludeSemantics: true,
          child: tile,
        ),
      ),
    );
  }
}

/// Says which lap the reader is on, so a grid that just emptied itself reads as
/// a fresh start rather than lost progress.
class _LapBanner extends StatelessWidget {
  final ReadThroughCounts counts;
  final int booksThisLap;

  const _LapBanner({required this.counts, required this.booksThisLap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final appColors = AppColors.of(context);

    final bibles = counts.wholeBible;
    final progress = booksThisLap / 66;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gap16, AppSpacing.gap6, AppSpacing.gap16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gap20, AppSpacing.gap16,
            AppSpacing.gap20, AppSpacing.gap20),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          border: Border.all(color: appColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.bibleProgressLapHeader(
                          counts.currentLap(ReadThroughScope.oldTestament),
                          counts.currentLap(ReadThroughScope.newTestament),
                        ),
                        style: textTheme.labelSmall,
                      ),
                      const SizedBox(height: AppSpacing.gap6),
                      Text(
                        context.l10n.bibleProgressWholeBibleCount(bibles),
                        style: textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.gap12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$booksThisLap',
                      style: textTheme.titleLarge?.copyWith(
                        height: 1,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gap4),
                    Text(context.l10n.bibleProgressOf66Books,
                        style: textTheme.bodySmall),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gap16),
            ClipRRect(
              borderRadius: BorderRadius.circular(
                  8), // token-exempt: capsule radius = half of 16px bar height
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 16,
                backgroundColor: colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Explains the two tile styles in the grid.
class _LapLegend extends StatelessWidget {
  const _LapLegend();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    Widget key(Widget swatch, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            swatch,
            const SizedBox(width: AppSpacing.gap8),
            Text(label, style: textTheme.bodySmall),
          ],
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gap16, AppSpacing.gap16, AppSpacing.gap16, 0),
      child: Row(
        children: [
          key(
            Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: appColors.primarySoft,
                borderRadius: BorderRadius.circular(
                    4), // token-exempt: legend swatch radius matches DashedRoundedBorderPainter
                border: Border.all(color: appColors.primaryLine),
              ),
            ),
            context.l10n.bibleProgressReadThisLap,
          ),
          const SizedBox(width: AppSpacing.gap16),
          key(
            CustomPaint(
              foregroundPainter: DashedRoundedBorderPainter(
                color: appColors.borderStrong,
                radius: 4,
                dashLength: 2,
                gapLength: 2,
              ),
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(
                      4), // token-exempt: legend swatch radius matches DashedRoundedBorderPainter
                ),
              ),
            ),
            context.l10n.bibleProgressReadEarlierLap,
          ),
        ],
      ),
    );
  }
}
