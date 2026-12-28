// Displays a NavigationRail on wide layouts and the drawn AppNavBar on narrow
// ones by switching based on the current width. On the web, laptop widths get a
// top bar instead.
import 'package:bible_read/l10n/l10n.dart';
import 'package:flutter/material.dart';

import 'app_nav_bar.dart';
import 'app_top_bar.dart';
import 'nav_glyphs.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';

/// A scaffold that adapts its navigation UI to the screen width.
///
/// Required parameters are [selectedIndex], [onDestinationSelected], [pages],
/// and [destinations]. The [pages] and [destinations] lists should have the
/// same length so each destination maps to a page.
class ResponsiveScaffold extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<Widget> pages;
  final List<NavigationDestination> destinations;
  final Widget? appBar;
  final Widget? drawer;
  final int? contentIndex;
  final GlobalKey<ScaffoldState>? scaffoldKey;
  final Widget? offlineBanner;

  /// Buttons at the right end of the laptop top bar.
  final List<Widget> topBarActions;

  /// When given, [pages] sit inside their own navigator, so pages pushed from
  /// them open within the shell and its navigation stays on screen.
  final GlobalKey<NavigatorState>? navigatorKey;

  const ResponsiveScaffold({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.pages,
    required this.destinations,
    this.appBar,
    this.drawer,
    this.contentIndex,
    this.scaffoldKey,
    this.offlineBanner,
    this.topBarActions = const [],
    this.navigatorKey,
  });

  @override
  State<ResponsiveScaffold> createState() => _ResponsiveScaffoldState();
}

class _ResponsiveScaffoldState extends State<ResponsiveScaffold> {
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.selectedIndex);
  }

  @override
  void didUpdateWidget(covariant ResponsiveScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      _pageController.jumpToPage(widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = Breakpoints.of(context);
    final bool hasNavigation = widget.destinations.length > 1;
    final int safeSelected = widget.destinations.isEmpty
        ? 0
        : widget.selectedIndex.clamp(0, widget.destinations.length - 1);

    return Scaffold(
      key: widget.scaffoldKey,
      appBar: widget.appBar is PreferredSizeWidget
          ? widget.appBar as PreferredSizeWidget
          : null,
      drawer: widget.drawer,
      body: Column(
        children: [
          if (screen == ScreenSize.laptop && hasNavigation)
            AppTopBar(
              selectedIndex: safeSelected,
              onDestinationSelected: widget.onDestinationSelected,
              destinations: widget.destinations,
              actions: widget.topBarActions,
            ),
          if (widget.offlineBanner != null) widget.offlineBanner!,
          Expanded(
            child: Row(
              children: [
                if (screen == ScreenSize.tablet && hasNavigation)
                  _buildRail(context, safeSelected),
                Expanded(
                  child: widget.navigatorKey == null
                      ? _buildPages()
                      // Its own semantics container: a route hides what was
                      // painted before it in the same one, which would take
                      // the top bar and rail away from screen readers.
                      : Semantics(
                          container: true,
                          explicitChildNodes: true,
                          child: Navigator(
                            key: widget.navigatorKey,
                            onGenerateRoute: (settings) =>
                                MaterialPageRoute<void>(
                              settings: settings,
                              builder: (_) => _buildPages(),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: screen != ScreenSize.phone || !hasNavigation
          ? null
          : AppNavBar(
              selectedIndex: safeSelected,
              onDestinationSelected: widget.onDestinationSelected,
              destinations: widget.destinations,
            ),
    );
  }

  Widget _buildPages() => PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(), // Disable swipe
        children: widget.pages,
      );

  Widget _buildRail(BuildContext context, int selectedIndex) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final web = Breakpoints.web;
    final labelStyle = web
        ? theme.textTheme.labelMedium?.copyWith(fontSize: 13)
        : theme.textTheme.labelMedium;

    final rail = NavigationRail(
      selectedIndex: selectedIndex,
      onDestinationSelected: widget.onDestinationSelected,
      labelType: NavigationRailLabelType.all,
      minWidth: web ? 88 : null,
      useIndicator: web ? false : null,
      selectedLabelTextStyle: labelStyle?.copyWith(
        color: colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: labelStyle?.copyWith(
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
      leading: web
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap20),
              child: BookGlyph(color: colorScheme.onSurface),
            )
          : const SizedBox(height: AppSpacing.gap16),
      destinations: [
        for (final d in widget.destinations)
          NavigationRailDestination(
            icon: d.icon,
            selectedIcon: d.selectedIcon ?? d.icon,
            label: Text(d.label),
            padding: web
                ? const EdgeInsets.symmetric(vertical: AppSpacing.gap8)
                : null,
          ),
      ],
    );
    if (!web) return rail;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: context.l10n.shellNavigation,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border:
              Border(right: BorderSide(color: AppColors.of(context).border)),
        ),
        child: rail,
      ),
    );
  }
}
