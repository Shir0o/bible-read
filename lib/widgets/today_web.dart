// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/group_member_progress.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'focus_ring_ink_well.dart';
import 'member_presence_stack.dart';
import 'skeleton.dart';

/// The pieces of the website's Today page. The phone and tablet apps never
/// build these.

/// Text in the interface face at one of the website's sizes.
TextStyle webText(
  BuildContext context,
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
}) =>
    Theme.of(context).textTheme.bodyLarge!.copyWith(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: 0,
        );

/// Text in the serif face at one of the website's sizes.
TextStyle webSerifText(
  BuildContext context,
  double size, {
  FontWeight weight = FontWeight.w500,
  Color? color,
  double height = 1.3,
  double letterSpacing = 0,
}) =>
    Theme.of(context).textTheme.titleLarge!.copyWith(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing,
        );

/// Inside a card: the padding and its 1px border.
double webCardPadding(BuildContext context) =>
    1 +
    (Breakpoints.of(context) == ScreenSize.phone
        ? AppSpacing.gap20
        : AppSpacing.gap24);

/// A large button: filled when [primary], outlined otherwise.
class WebButton extends StatelessWidget {
  const WebButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = true,
    this.height = 54,
    this.minWidth = 0,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final double height;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final line = AppColors.of(context).primaryLine;
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(minWidth, height)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 26, vertical: AppSpacing.gap8),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      textStyle: WidgetStatePropertyAll(
        webText(
          context,
          primary && height >= 54 ? 16 : 15,
          weight: primary && height >= 54 ? FontWeight.w700 : FontWeight.w600,
          height: 1.3,
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => !primary
            ? colorScheme.surfaceContainerLowest
            : states.contains(WidgetState.disabled)
                ? AppColors.of(context).primarySoft
                : colorScheme.primary,
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? colorScheme.onSurfaceVariant
            : primary
                ? colorScheme.onPrimary
                : colorScheme.primary,
      ),
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(
                color: primary ? colorScheme.onSurface : colorScheme.primary,
                width: 3,
              )
            : primary
                ? BorderSide.none
                : BorderSide(color: line),
      ),
    );
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: icon == null ? null : Icon(icon, size: AppSpacing.iconMd),
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// A card on the page: paper surface, hairline border, rounded corners.
class _Card extends StatelessWidget {
  const _Card({required this.child, required this.padding});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          side: BorderSide(color: AppColors.of(context).border),
        ),
        child: Padding(padding: padding, child: child),
      );
}

/// A heading row, always the same height so that the cards under two of them
/// start level, and the card itself, which fills the height it is given.
class TodaySection extends StatelessWidget {
  const TodaySection({
    super.key,
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: webText(
                      context,
                      15,
                      weight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              if (actionLabel != null)
                // The text itself ends on the card's edge.
                Material(
                  type: MaterialType.transparency,
                  child: FocusRingInkWell(
                    onTap: onAction!,
                    borderRadius: BorderRadius.circular(AppSpacing.rSmall),
                    child: Semantics(
                      button: true,
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minHeight: 44, minWidth: 44),
                        child: Align(
                          alignment: Alignment.centerRight,
                          widthFactor: 1,
                          child: Text(
                            actionLabel!,
                            style: webText(
                              context,
                              14,
                              weight: FontWeight.w600,
                              color: colorScheme.primary,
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
        if (Breakpoints.isLaptop(context)) Expanded(child: child) else child,
      ],
    );
  }
}

/// [reference] with each chapter kept on the same line as its book.
String _unbroken(String reference) =>
    reference.replaceAll(RegExp(r' (?=\d)'), '\u00a0');

/// The main card: what to read, in large type, and what to do about it.
class TodayHero extends StatelessWidget {
  const TodayHero({
    super.key,
    required this.icon,
    required this.label,
    required this.headline,
    this.trailing,
    this.body,
    required this.actions,
    this.footer,
  });

  final IconData icon;
  final String label;
  final String headline;
  final String? trailing;
  final String? body;

  /// Side by side, or under each other and full width on a phone.
  final List<Widget> actions;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final screen = Breakpoints.of(context);
    final laptop = screen == ScreenSize.laptop;
    final size = switch (screen) {
      ScreenSize.phone => 26.0,
      ScreenSize.tablet => 40.0,
      ScreenSize.laptop => 56.0,
    };
    final small = webText(
      context,
      14,
      weight: FontWeight.w600,
      color: colorScheme.onSurfaceVariant,
      height: 1.3,
    );

    return _Card(
      padding: EdgeInsets.all(webCardPadding(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.gap12,
            runSpacing: AppSpacing.gap4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: colorScheme.primary),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: small.copyWith(color: colorScheme.primary),
                    ),
                  ),
                ],
              ),
              if (trailing != null) Text(trailing!, style: small),
            ],
          ),
          if (laptop) const Spacer(),
          Padding(
            padding: laptop
                ? const EdgeInsets.symmetric(vertical: AppSpacing.gap20)
                : const EdgeInsets.only(top: 14, bottom: AppSpacing.gap24),
            child: Text(
              _unbroken(headline),
              // Already display-sized, so it grows less than the rest.
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: screen == ScreenSize.phone ? 2 : 1.3),
              style: webSerifText(
                context,
                size,
                height: 1.15,
                letterSpacing: -0.5,
              ),
            ),
          ),
          if (laptop) const Spacer(),
          if (body != null) ...[
            Text(
              body!,
              style: webText(
                context,
                15,
                height: 1.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.gap20),
          ],
          if (screen == ScreenSize.phone)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: actions,
            )
          else
            Wrap(spacing: 10, runSpacing: 10, children: actions),
          if (footer != null) footer!,
        ],
      ),
    );
  }
}

/// A card that opens something: an icon tile, a title over a line of detail,
/// and a chevron. Gold when [highlighted].
class TodayRow extends StatelessWidget {
  const TodayRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.highlighted = false,
  });

  final Widget Function(Color color) icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);
    final radius = BorderRadius.circular(AppSpacing.rCard);

    return Semantics(
      button: true,
      child: Material(
        color: highlighted
            ? Color.alphaBlend(appColors.accentSoft, colorScheme.surface)
            : colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: highlighted
                ? colorScheme.tertiary.withValues(alpha: 0.18)
                : appColors.border,
          ),
        ),
        child: FocusRingInkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 84),
            child: Padding(
              padding: EdgeInsets.all(webCardPadding(context)),
              child: Row(
                spacing: 14,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: highlighted
                          ? colorScheme.tertiary
                          : appColors.primarySoft,
                      borderRadius: BorderRadius.circular(AppSpacing.rChip),
                    ),
                    alignment: Alignment.center,
                    child: icon(
                      highlighted
                          ? colorScheme.onTertiary
                          : colorScheme.primary,
                    ),
                  ),
                  Expanded(
                    child: _TitleAndDetail(
                      title: Text(
                        title,
                        style: webText(
                          context,
                          15,
                          weight: FontWeight.w600,
                          height: 1.3,
                          color: highlighted
                              ? colorScheme.onTertiaryContainer
                              : null,
                        ),
                      ),
                      detail: subtitle,
                    ),
                  ),
                  if (trailing != null) trailing!,
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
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

class _TitleAndDetail extends StatelessWidget {
  const _TitleAndDetail({required this.title, required this.detail});

  final Widget title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.gap2,
        children: [
          title,
          Text(
            detail,
            style: webText(
              context,
              13,
              height: 1.4,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.75),
            ),
          ),
        ],
      );
}

/// Up to three overlapping initials.
class TodayReaders extends StatelessWidget {
  const TodayReaders({super.key, required this.members});

  final List<GroupMemberProgressData> members;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: MemberPresenceStack(
          members: members.take(3).toList(),
          size: 30,
          showDoneBadge: false,
          ringColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        ),
      );
}

/// A card of rows with hairlines between them.
class TodayList extends StatelessWidget {
  const TodayList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Card(
        padding: EdgeInsets.symmetric(
          horizontal: webCardPadding(context),
          vertical: AppSpacing.gap4 + 1,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : Border(
                          top: BorderSide(color: AppColors.of(context).border),
                        ),
                ),
                child: Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 1),
                  child: child,
                ),
              ),
          ],
        ),
      );
}

/// One day of the week list: its name, its reading, and a check once read.
class TodayWeekRow extends StatelessWidget {
  const TodayWeekRow({
    super.key,
    required this.day,
    required this.reading,
    required this.done,
    required this.today,
  });

  final String day;
  final String reading;
  final bool done;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        spacing: 14,
        children: [
          SizedBox(
            // One width for every day, so the readings line up.
            width: MediaQuery.textScalerOf(context).scale(32),
            child: Text(
              day,
              style: webText(
                context,
                13,
                weight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap4),
              child: Text(
                _unbroken(reading),
                style: webSerifText(
                  context,
                  16,
                  weight: today ? FontWeight.w500 : FontWeight.w400,
                ),
              ),
            ),
          ),
          if (done)
            Semantics(
              label: context.l10n.webTodayRead,
              child: const TodayCheck(size: 24),
            )
          else if (today)
            Container(
              constraints: const BoxConstraints(minHeight: 24),
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: AppColors.of(context).primarySoft,
                borderRadius: BorderRadius.circular(AppSpacing.rChip),
              ),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  context.l10n.homeMiniStatusToday,
                  style: webText(
                    context,
                    12,
                    weight: FontWeight.w700,
                    color: colorScheme.primary,
                    height: 1.3,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A serif title over a line of detail, with a chevron when it opens something.
class TodayListRow extends StatelessWidget {
  const TodayListRow({
    super.key,
    required this.title,
    required this.detail,
    this.onTap,
  });

  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: onTap == null ? 72 : 68),
      child: Row(
        spacing: AppSpacing.gap12,
        children: [
          Expanded(
            child: _TitleAndDetail(
              title: Text(title, style: webSerifText(context, 17)),
              detail: detail,
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: FocusRingInkWell(
        onTap: onTap!,
        borderRadius: BorderRadius.circular(AppSpacing.rSmall),
        child: row,
      ),
    );
  }
}

/// A white check on a filled circle.
class TodayCheck extends StatelessWidget {
  const TodayCheck({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.primary,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.check_rounded,
        size: size * 0.64,
        color: colorScheme.onPrimary,
      ),
    );
  }
}

/// Lays Today out in one column on a phone, two on a tablet and three on a
/// laptop. Every column edge is shared: the hero is exactly as wide as the two
/// cards under it.
class TodayGrid extends StatelessWidget {
  const TodayGrid({
    super.key,
    required this.hero,
    required this.side,
    required this.rows,
    this.last,
    this.allOnPhone = false,
  });

  final Widget hero;

  /// Beside the hero on a laptop, under the rows on a tablet.
  final Widget side;
  final List<Widget> rows;

  /// The row after [side].
  final Widget? last;

  /// Whether a phone shows [side] and [last] too.
  final bool allOnPhone;

  @override
  Widget build(BuildContext context) {
    final screen = Breakpoints.of(context);
    final last = this.last;
    if (screen == ScreenSize.phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.gap12,
        children: [
          hero,
          if (allOnPhone) side,
          ...rows,
          if (allOnPhone && last != null) last,
        ],
      );
    }

    final gap =
        screen == ScreenSize.laptop ? AppSpacing.gap24 : AppSpacing.gap16;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = screen == ScreenSize.laptop ? 3 : 2;
        double span(int count) =>
            (constraints.maxWidth - gap * (columns - 1)) / columns * count +
            gap * (count - 1);

        Widget line(List<(int, Widget)> cells) => IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  for (final (count, child) in cells)
                    SizedBox(width: span(count), child: child),
                ],
              ),
            );

        // A line that is not full stretches its first card over the gap.
        List<Widget> lines(List<Widget> cards) => [
              for (var i = 0; i < cards.length; i += columns)
                line([
                  for (var j = i; j < cards.length && j < i + columns; j++)
                    (
                      j == i && cards.length - i < columns
                          ? columns - (cards.length - i) + 1
                          : 1,
                      cards[j],
                    ),
                ]),
            ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: gap,
          children: screen == ScreenSize.laptop
              ? [
                  line([(2, hero), (1, side)]),
                  ...lines([...rows, if (last != null) last]),
                ]
              : [hero, ...lines(rows), side, if (last != null) last],
        );
      },
    );
  }
}

/// Stands in for [TodayGrid] while the page loads.
class TodayGridSkeleton extends StatelessWidget {
  const TodayGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget section(double height) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(
              height: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Skeleton(width: 120, height: 14, radius: 6),
              ),
            ),
            Skeleton(height: height, radius: AppSpacing.rCard),
          ],
        );
    const row = Skeleton(height: 90, radius: AppSpacing.rCard);
    return TodayGrid(
      hero: section(Breakpoints.isLaptop(context) ? 294 : 212),
      side: section(294),
      rows: const [row, row],
      last: row,
    );
  }
}
