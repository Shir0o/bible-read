// Layout pieces shared by the website's Circle pages.
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../../theme/web_button_styles.dart';
import '../focus_ring_ink_well.dart';

export '../../theme/web_button_styles.dart';

/// Keeps controls at full size in desktop browsers, where Flutter would
/// otherwise shrink them below the design's sizes and a 44px target.
class WebControls extends StatelessWidget {
  const WebControls({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(
          visualDensity: VisualDensity.standard,
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
        child: child,
      );
}

/// A page under Circle: a link back, a large title, the content, and on a
/// laptop an optional second column (below the content on narrower windows).
class WebSubPage extends StatelessWidget {
  const WebSubPage({
    super.key,
    required this.backLabel,
    required this.title,
    required this.child,
    this.onBack,
    this.side,
    this.sideWidth = 380,
    this.gap = 28,
    this.titleGap = AppSpacing.gap24,
  });

  final String backLabel;

  /// What the back link does; leaves the page when null.
  final VoidCallback? onBack;
  final String title;
  final Widget child;
  final Widget? side;

  /// The second column's width; null gives both columns half.
  final double? sideWidth;

  /// The space above [side] when it sits below [child].
  final double gap;

  /// The space under the title.
  final double titleGap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = Breakpoints.of(context);
    final padding = Breakpoints.pagePadding(context);
    final side = this.side;

    final Widget body;
    if (side == null) {
      body = child;
    } else if (size == ScreenSize.laptop) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: child),
          const SizedBox(width: 48),
          if (sideWidth == null)
            Expanded(child: side)
          else
            SizedBox(width: sideWidth, child: side),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [child, SizedBox(height: gap), side],
      );
    }

    return WebControls(
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: SafeArea(
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: Breakpoints.maxPageWidth,
                ),
                child: Padding(
                  // The back link's own height takes the place of part of the
                  // top padding.
                  padding: padding.copyWith(top: padding.top - 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: const Key('web-back'),
                          onPressed:
                              onBack ?? () => Navigator.of(context).maybePop(),
                          style: WebButtons.link(),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.chevron_left, size: 20),
                              const SizedBox(width: AppSpacing.gap4),
                              Flexible(child: Text(backLabel)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap4),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: switch (size) {
                              ScreenSize.phone => 28,
                              ScreenSize.tablet => 34,
                              ScreenSize.laptop => 42,
                            },
                            height: 1.15,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      SizedBox(height: titleGap),
                      body,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card: paper surface, hairline border, rounded corners.
class WebCard extends StatelessWidget {
  const WebCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          side: BorderSide(color: AppColors.of(context).border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      );
}

/// A card of rows separated by hairlines.
class WebRows extends StatelessWidget {
  const WebRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => WebCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Divider(height: 1, color: AppColors.of(context).border),
              child,
            ],
          ],
        ),
      );
}

/// A row that opens something: a title over a line of detail, and a chevron.
class WebLinkRow extends StatelessWidget {
  const WebLinkRow({
    super.key,
    required this.title,
    required this.detail,
    required this.onTap,
    this.danger = false,
    this.minHeight = 64,
  });

  final String title;
  final String detail;
  final VoidCallback onTap;
  final bool danger;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return FocusRingInkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.rSmall),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gap20,
            vertical: AppSpacing.gap12,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: danger ? colorScheme.error : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gap2),
                    Text(detail, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              Icon(Icons.chevron_right, color: colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small dim heading over a card.
class WebSectionLabel extends StatelessWidget {
  const WebSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.gap8),
        child: Semantics(
          header: true,
          child: Text(
            text,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontSize: 15,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      );
}

/// The serif heading of a second column, over its links.
class WebAside extends StatelessWidget {
  const WebAside({super.key, required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontSize: 22, height: 1.2),
            ),
          ),
          const SizedBox(height: AppSpacing.gap12),
          WebRows(children: rows),
        ],
      );
}

/// A square-cornered choice chip, 44 high.
class WebChip extends StatelessWidget {
  const WebChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.fontSize = 13,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppSpacing.rChip);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? colors.primaryLine : colors.borderStrong,
          ),
        ),
        child: FocusRingInkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gap16,
                vertical: AppSpacing.gap8,
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontSize: fontSize,
                    color: selected
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
