import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The three layouts, by window width.
enum ScreenSize { phone, tablet, laptop }

/// Shared layout sizes: where the layout changes and how wide a page may grow.
class Breakpoints {
  Breakpoints._();

  /// Whether to use the website's design. False in the phone and tablet apps,
  /// whose look must not change with it.
  static bool get web => debugWeb ?? kIsWeb;

  /// Set by tests to see the website's design; reset it to null afterwards.
  @visibleForTesting
  static bool? debugWeb;

  /// From here up: a rail on the left instead of the bottom bar.
  static const double tablet = 600;

  /// From here up, on the web: a top bar instead of the rail.
  static const double laptop = 1100;

  /// The widest a page's content grows, its side padding included.
  static const double maxPageWidth = 1280;

  static ScreenSize of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (web && width >= laptop) return ScreenSize.laptop;
    if (width >= tablet) return ScreenSize.tablet;
    return ScreenSize.phone;
  }

  static bool isLaptop(BuildContext context) =>
      of(context) == ScreenSize.laptop;

  /// Padding around a page's content in the web design.
  static EdgeInsets pagePadding(BuildContext context) => switch (of(context)) {
        ScreenSize.phone => const EdgeInsets.fromLTRB(20, 20, 20, 32),
        ScreenSize.tablet => const EdgeInsets.fromLTRB(36, 32, 36, 48),
        ScreenSize.laptop => const EdgeInsets.fromLTRB(40, 44, 40, 64),
      };
}

/// Centres a web page's content, capped at [Breakpoints.maxPageWidth] and
/// padded for the window size. Put it inside the page's scroll view.
class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Breakpoints.maxPageWidth),
          child: Padding(
            padding: Breakpoints.pagePadding(context),
            child: child,
          ),
        ),
      );
}
