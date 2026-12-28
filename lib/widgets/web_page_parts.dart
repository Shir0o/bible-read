import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'focus_ring_ink_well.dart';
import 'plan_day_list.dart';

/// Pieces shared by the Path, plan and Library pages of the website. The
/// phone and tablet apps never build these.

/// The serif face at one of the website's sizes.
TextStyle webSerif(BuildContext context, double size, {double height = 1.25}) =>
    Theme.of(context).textTheme.titleLarge!.copyWith(
          fontSize: size,
          height: height,
          letterSpacing: size >= 24 ? -0.3 : -0.2,
        );

/// A day's chapters on one line: "Ezekiel 27–30, Hebrews 4". Readings that
/// already name a range are shown as they are.
String webPassage(BuildContext context, List<String> readings) =>
    readings.every(_singleChapter.hasMatch)
        ? formatChapterRun(readings, bookName: context.bibleRef)
            .replaceAll(' · ', ', ')
        : readings.map(context.bibleRef).join(', ');

final _singleChapter = RegExp(r'^[^:–-]+ \d+$');

/// A button at least [height] tall.
ButtonStyle webButton(double height) =>
    ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(64, height)));

/// Keeps "1 Peter" and "James 4" on one line where space is narrow. Long names may
/// still break before the chapter.
String webUnbroken(String passage) => [
      for (final run in passage.split(', '))
        run.length <= 14
            ? run.replaceAll(' ', '\u00A0')
            : run.replaceFirstMapped(
                RegExp(r'^([1-3]) '),
                (match) => '${match[1]}\u00A0',
              ),
    ].join(', ');

/// Buttons keep their full height on desktop browsers, where the default
/// density would shrink them below the 44px target.
Widget webDensity(BuildContext context, Widget child) {
  final theme = Theme.of(context);
  const target = ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(44, 44)));
  return Theme(
    data: theme.copyWith(
      visualDensity: VisualDensity.standard,
      textButtonTheme: TextButtonThemeData(
        style: target.merge(theme.textButtonTheme.style),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: target.merge(theme.iconButtonTheme.style),
      ),
    ),
    child: child,
  );
}

/// Whether cards have room side by side: not on a phone or a narrow tablet, nor
/// with large text.
bool webSideBySide(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 760 &&
    MediaQuery.textScalerOf(context).scale(1) <= 1.4;

/// The size of a page's title in the current layout.
double webTitleSize(BuildContext context) => switch (Breakpoints.of(context)) {
      ScreenSize.phone => 28,
      ScreenSize.tablet => 34,
      ScreenSize.laptop => 42,
    };

/// A pushed page: a link back, a large title, then [child], all scrolling
/// together.
class WebSubPage extends StatelessWidget {
  const WebSubPage({
    super.key,
    required this.backLabel,
    required this.title,
    required this.child,
    this.controller,
    this.titleGap = AppSpacing.gap24,
  });

  /// The page the link goes back to.
  final String backLabel;
  final String title;
  final Widget child;
  final ScrollController? controller;

  /// The space between the title and [child].
  final double titleGap;

  @override
  Widget build(BuildContext context) {
    final padding = Breakpoints.pagePadding(context);
    // The arrow's own blank edge hangs left of the page's text, and the link
    // reaches into the top padding to keep a full-height target.
    const hang = AppSpacing.gap8;
    return webDensity(
      context,
      SafeArea(
        child: SingleChildScrollView(
          controller: controller,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: Breakpoints.maxPageWidth),
              child: Padding(
                padding: padding.copyWith(
                  left: padding.left - hang,
                  top: padding.top - AppSpacing.gap12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _BackLink(label: backLabel),
                    ),
                    const SizedBox(height: AppSpacing.gap4),
                    Padding(
                      padding: const EdgeInsets.only(left: hang),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: webSerif(
                                context,
                                webTitleSize(context),
                                height: 1.15,
                              ),
                            ),
                          ),
                          SizedBox(height: titleGap),
                          child,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BackLink extends StatelessWidget {
  const _BackLink({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      label: '${context.l10n.subHeaderBackTooltip}, $label',
      excludeSemantics: true,
      onTap: () => Navigator.of(context).maybePop(),
      child: Material(
        type: MaterialType.transparency,
        child: FocusRingInkWell(
          onTap: () => Navigator.of(context).maybePop(),
          borderRadius: BorderRadius.circular(AppSpacing.rChip),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.gap12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chevron_left, size: 26, color: primary),
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: primary),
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

/// A quiet label above a card, such as "Consistency".
class WebSectionLabel extends StatelessWidget {
  const WebSectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// The paper card the website's sections sit on.
class WebCard extends StatelessWidget {
  const WebCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.gap20),
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Replaces the paper surface; such a card has no border.
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? Theme.of(context).colorScheme.surfaceContainerLowest,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          side: color != null
              ? BorderSide.none
              : BorderSide(
                  color: borderColor ?? AppColors.of(context).border,
                ),
        ),
        child: Padding(padding: padding, child: child),
      );
}

/// Children in [columns] equal columns, each row as tall as its tallest child.
/// Large text halves the columns so that words still fit.
class WebGrid extends StatelessWidget {
  const WebGrid({
    super.key,
    required this.columns,
    required this.children,
    this.gap = AppSpacing.gap12,
  });

  final int columns;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final phone = Breakpoints.of(context) == ScreenSize.phone;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final tight = phone ? large : !webSideBySide(context);
    final count = tight ? (columns / 2).ceil() : columns;
    if (count == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: children,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: gap,
      children: [
        for (var row = 0; row < children.length; row += count)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: [
                for (var i = row; i < row + count; i++)
                  Expanded(
                    child: i < children.length
                        ? children[i]
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A row that leads somewhere: a label, an optional second line, a chevron.
class WebLinkRow extends StatelessWidget {
  const WebLinkRow({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.danger = false,
    this.divider = true,
    this.minHeight = 64,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.gap20,
      vertical: AppSpacing.gap12,
    ),
  });

  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;

  /// Whether a hairline follows the row.
  final bool divider;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: divider
            ? Border(bottom: BorderSide(color: AppColors.of(context).border))
            : null,
      ),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: FocusRingInkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppSpacing.rSmall),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: padding,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: danger ? colorScheme.error : null,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: AppSpacing.gap2),
                            Text(subtitle!, style: theme.textTheme.bodyMedium),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.gap12),
                    Icon(
                      Icons.chevron_right,
                      size: AppSpacing.iconMd,
                      color: colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of several choices: lavender with a filled dot when [selected].
class WebChoiceCard extends StatelessWidget {
  const WebChoiceCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.detail,
    this.child,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  /// A closing line, such as "Ends Jan 19, 2027". Cards with one are roomier
  /// and have a serif title.
  final String? detail;

  /// Controls under the text; they take their own taps.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final roomy = detail != null;
    final radius = BorderRadius.circular(AppSpacing.rCard);
    return Material(
      color: selected
          ? colorScheme.primaryContainer
          : colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? colorScheme.primary : appColors.borderStrong,
          width: selected ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment:
            roomy ? MainAxisAlignment.start : MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            checked: selected,
            inMutuallyExclusiveGroup: true,
            button: true,
            label: [title, subtitle, if (roomy) detail!].join(', '),
            excludeSemantics: true,
            onTap: onTap,
            child: FocusRingInkWell(
              onTap: onTap,
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 76),
                child: Padding(
                  padding: roomy
                      ? const EdgeInsets.all(AppSpacing.gap20)
                      : const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gap16,
                          vertical: AppSpacing.gap12,
                        ),
                  child: Row(
                    crossAxisAlignment: roomy
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: roomy
                                  ? webSerif(context, 21)
                                  : theme.textTheme.titleMedium,
                            ),
                            SizedBox(
                              height: roomy ? AppSpacing.gap4 : AppSpacing.gap2,
                            ),
                            Text(
                              subtitle,
                              style: roomy
                                  ? theme.textTheme.bodyLarge?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    )
                                  : theme.textTheme.bodyMedium,
                            ),
                            if (roomy) ...[
                              const SizedBox(height: AppSpacing.gap8),
                              Text(
                                detail!,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.gap12),
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.surfaceContainerLowest,
                          border: Border.all(
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.outline,
                            width: selected ? 7 : 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (child != null) child!,
        ],
      ),
    );
  }
}

/// Reading days as a dated list: the date on the left, the passage beside it.
class WebDayRows extends StatelessWidget {
  const WebDayRows({super.key, required this.days});

  final List<({String date, String passage})> days;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in days)
          Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap12),
            decoration: BoxDecoration(
              border:
                  Border(top: BorderSide(color: AppColors.of(context).border)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(98),
                  child: Text(
                    day.date,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    webUnbroken(day.passage),
                    style: webSerif(context, 18),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A colour swatch with its meaning.
class WebLegendItem extends StatelessWidget {
  const WebLegendItem({
    super.key,
    required this.fill,
    required this.label,
    this.border,
  });

  final Color fill;
  final Color? border;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.gap6,
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AppSpacing.gap4),
              border: border == null
                  ? null
                  : Border.all(color: border!, width: 1.5),
            ),
          ),
          Flexible(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      );
}

/// Two columns on a laptop, [main] beside a [sideWidth] wide [side]; stacked
/// everywhere else.
class WebColumns extends StatelessWidget {
  const WebColumns({
    super.key,
    required this.main,
    required this.side,
    required this.sideWidth,
    this.gap = 48,
    this.stickyTo,
  });

  final Widget main;
  final Widget side;
  final double sideWidth;
  final double gap;

  /// When set, [side] stays in view while this page scrolls beside [main].
  final ScrollController? stickyTo;

  @override
  Widget build(BuildContext context) {
    final size = Breakpoints.of(context);
    if (size == ScreenSize.laptop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: main),
          SizedBox(width: gap),
          if (stickyTo case final controller?)
            _Sticky(
              controller: controller,
              child: SizedBox(width: sideWidth, child: side),
            )
          else
            SizedBox(width: sideWidth, child: side),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: size == ScreenSize.phone ? AppSpacing.gap24 : AppSpacing.gap32,
      children: [main, side],
    );
  }
}

/// Holds [child] below the top of the page while its row scrolls past.
class _Sticky extends StatelessWidget {
  const _Sticky({required this.controller, required this.child});

  final ScrollController controller;
  final Widget child;

  double _shift(BuildContext context) {
    final row = context.findAncestorRenderObjectOfType<RenderFlex>();
    final box = context.findRenderObject();
    if (!controller.hasClients ||
        row == null ||
        !row.hasSize ||
        box is! RenderBox ||
        !box.hasSize) {
      return 0;
    }
    final rowTop =
        RenderAbstractViewport.of(row).getOffsetToReveal(row, 0).offset;
    final room = math.max(0.0, row.size.height - box.size.height);
    return (controller.offset + AppSpacing.gap32 - rowTop).clamp(0.0, room);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, _shift(context)),
          child: child,
        ),
        child: child,
      );
}

/// Shows [builder] as a centred dialog, or as a bottom sheet on a phone-sized
/// window.
Future<T?> showWebDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final scrim = AppColors.of(context).scrim;
  if (Breakpoints.of(context) == ScreenSize.phone) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      barrierColor: scrim,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          child: webDensity(context, builder(context)),
        ),
      ),
    );
  }
  return showDialog<T>(
    context: context,
    barrierColor: scrim,
    builder: (context) => Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.rSheet),
      ),
      child: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.gap32),
          child: webDensity(context, builder(context)),
        ),
      ),
    ),
  );
}
