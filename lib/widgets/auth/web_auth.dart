// The pieces the website's sign-in surfaces share. Unused in the apps.
import 'dart:async';
import 'dart:math' as math;

import 'package:bible_read/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../services/locale_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../focus_ring_ink_well.dart';
import '../nav_glyphs.dart';

/// The web's look for a button, with a clear ring while it has keyboard focus.
/// [filled] is the primary action; the others sit on the page or a card.
ButtonStyle webButtonStyle(
  BuildContext context, {
  bool filled = false,
  Color? foreground,
  double height = AppSpacing.buttonHeight,
}) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final ring = filled ? colors.onSurface : colors.primary;
  final rest = filled
      ? BorderSide.none
      : BorderSide(color: colors.primary.withValues(alpha: 0.4));
  return ButtonStyle(
    // Browsers on a computer default to compact, which would shave the height.
    visualDensity: VisualDensity.standard,
    minimumSize: WidgetStatePropertyAll(Size(44, height)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(
        horizontal: AppSpacing.gap24,
        vertical: AppSpacing.gap8,
      ),
    ),
    backgroundColor:
        filled ? null : WidgetStatePropertyAll(colors.surfaceContainerLowest),
    foregroundColor:
        WidgetStatePropertyAll(filled ? colors.onPrimary : foreground),
    textStyle: WidgetStatePropertyAll(
      theme.textTheme.labelLarge?.copyWith(
        fontSize: filled ? 16 : 15,
        fontWeight: filled ? FontWeight.w700 : FontWeight.w600,
      ),
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: ring, width: 3)
          : rest,
    ),
  );
}

/// A text-only button, such as "Forgot password?".
ButtonStyle webLinkStyle(BuildContext context, {Color? color}) {
  final theme = Theme.of(context);
  final ink = color ?? AppColors.of(context).primaryPress;
  return ButtonStyle(
    visualDensity: VisualDensity.standard,
    minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 2),
    ),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    foregroundColor: WidgetStatePropertyAll(ink),
    textStyle: WidgetStatePropertyAll(
      theme.textTheme.labelLarge?.copyWith(fontSize: 15),
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: ink, width: 3)
          : BorderSide.none,
    ),
  );
}

/// Switches the website between English and Spanish. It names the language it
/// switches to in that language, so a visitor can find their own.
class WebLanguageSwitch extends StatelessWidget {
  const WebLanguageSwitch({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final spanish = Localizations.localeOf(context).languageCode == 'es';
    return TextButton.icon(
      style: webLinkStyle(context, color: color),
      onPressed: () =>
          unawaited(LocaleService.set(Locale(spanish ? 'en' : 'es'))),
      icon: const Icon(Icons.language, size: AppSpacing.iconSm),
      label: Text(
        spanish
            ? context.l10n.webLanguageEnglish
            : context.l10n.webLanguageSpanish,
      ),
    );
  }
}

/// A widest width that also holds while a parent measures heights, so that text
/// in an [IntrinsicHeight] is counted at the lines it will really take.
class WebMaxWidth extends SingleChildRenderObjectWidget {
  const WebMaxWidth(this.width, {super.key, required super.child});

  final double width;

  @override
  RenderConstrainedBox createRenderObject(BuildContext context) =>
      _RenderMaxWidth(BoxConstraints(maxWidth: width));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderConstrainedBox renderObject,
  ) =>
      renderObject.additionalConstraints = BoxConstraints(maxWidth: width);
}

class _RenderMaxWidth extends RenderConstrainedBox {
  _RenderMaxWidth(BoxConstraints constraints)
      : super(additionalConstraints: constraints);

  double _clamp(double width) =>
      math.min(width, additionalConstraints.maxWidth);

  @override
  double computeMinIntrinsicHeight(double width) =>
      super.computeMinIntrinsicHeight(_clamp(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      super.computeMaxIntrinsicHeight(_clamp(width));
}

/// The book mark and the app's name.
class WebBrand extends StatelessWidget {
  const WebBrand({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: FocusRingInkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.rSmall),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BookGlyph(color: theme.colorScheme.onSurface),
              const SizedBox(width: AppSpacing.gap12),
              Flexible(
                child: Text(
                  'Bible Read',
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 21),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A full-page account screen: the form on the left of a photograph on a
/// laptop, and under it on narrower windows.
class WebAuthLayout extends StatelessWidget {
  const WebAuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  static const double _formWidth = 420;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = Breakpoints.of(context);
    final laptop = screen == ScreenSize.laptop;
    final phone = screen == ScreenSize.phone;

    final photo = ExcludeSemantics(
      child: Image.asset(
        AppTheme.authHeroAssetPath,
        fit: BoxFit.cover,
        alignment: const Alignment(-0.2, 0.68),
      ),
    );

    final brand = Align(
      alignment: AlignmentDirectional.centerStart,
      // Home: back to the first page.
      child: WebBrand(
        onTap: () => Navigator.of(context).popUntil((route) => route.isFirst),
      ),
    );

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: theme.textTheme.displaySmall?.copyWith(
              fontSize: switch (screen) {
                ScreenSize.phone => 36,
                ScreenSize.tablet => 46,
                ScreenSize.laptop => 52,
              },
              height: 1.05,
              letterSpacing: -0.8,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.gap12),
        Text(
          subtitle,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontSize: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 28),
        ...children,
      ],
    );

    // Side margins that keep the column no wider than a form should be. Padding,
    // not a max width, so that the height is measured at the width it gets.
    EdgeInsets margins(double width, double side, double top, double bottom) {
      final horizontal = math.max(side, (width - _formWidth) / 2);
      return EdgeInsets.fromLTRB(horizontal, top, horizontal, bottom);
    }

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          if (laptop) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: height),
                      child: Padding(
                        padding: margins(constraints.maxWidth / 2, 40, 16, 56),
                        // The brand at the top, the form in the middle.
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            brand,
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: main,
                            ),
                            const SizedBox.shrink(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: photo),
              ],
            );
          }
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The photograph takes whatever height the form leaves.
                    Expanded(
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: phone ? 148 : 300),
                        child: Stack(
                          children: [Positioned.fill(child: photo)],
                        ),
                      ),
                    ),
                    Padding(
                      padding: phone
                          ? margins(constraints.maxWidth, 20, 12, 32)
                          : margins(constraints.maxWidth, 36, 20, 48),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          brand,
                          SizedBox(
                            height: phone ? AppSpacing.gap24 : AppSpacing.gap40,
                          ),
                          main,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A "Continue with …" button.
class WebProviderButton extends StatelessWidget {
  const WebProviderButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final Widget icon;
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: webButtonStyle(context, foreground: colors.onSurface),
        onPressed: onPressed,
        child: busy
            ? SizedBox.square(
                dimension: AppSpacing.iconMd,
                child: CircularProgressIndicator(
                  // token-exempt: button submitting
                  strokeWidth: 2,
                  color: colors.onSurface,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ExcludeSemantics(child: icon),
                  const SizedBox(width: AppSpacing.gap12),
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                ],
              ),
      ),
    );
  }
}

/// The primary button of a form, with a spinner while it submits.
class WebSubmitButton extends StatelessWidget {
  const WebSubmitButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: webButtonStyle(context, filled: true, height: 54),
          onPressed: onPressed,
          child: busy
              ? SizedBox.square(
                  dimension: AppSpacing.iconMd,
                  child: CircularProgressIndicator(
                    // token-exempt: button submitting
                    strokeWidth: 2,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                )
              : Text(label, textAlign: TextAlign.center),
        ),
      );
}

/// "or use your email", between two hairlines.
class WebOrDivider extends StatelessWidget {
  const WebOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = Expanded(
      child: Divider(color: AppColors.of(context).borderStrong),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap20),
      child: Row(
        children: [
          line,
          const SizedBox(width: AppSpacing.gap12),
          // Not flexible, so the two lines share all the room that is left.
          WebMaxWidth(
            200,
            child: Text(
              context.l10n.webOrUseEmail,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          line,
        ],
      ),
    );
  }
}

/// A field under its label, which also names it for screen readers.
class WebLabeled extends StatelessWidget {
  const WebLabeled({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: AppSpacing.gap6),
          Theme(
            data: Theme.of(context)
                .copyWith(visualDensity: VisualDensity.standard),
            child: Semantics(label: label, child: child),
          ),
        ],
      );
}

/// The "Show" / "Hide" button inside a password field.
class WebShowPassword extends StatelessWidget {
  const WebShowPassword({
    super.key,
    required this.visible,
    required this.onPressed,
  });

  final bool visible;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(end: AppSpacing.gap8),
        child: Tooltip(
          message: visible
              ? context.l10n.accountHidePassword
              : context.l10n.accountShowPassword,
          child: TextButton(
            style: webLinkStyle(context),
            onPressed: onPressed,
            child: Text(
              visible ? context.l10n.webHide : context.l10n.webShow,
            ),
          ),
        ),
      );
}
