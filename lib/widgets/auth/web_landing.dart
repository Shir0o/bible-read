// The website's front page for signed-out visitors. Unused in the apps.
import 'dart:async';

import 'package:bible_read/l10n/bible_books.dart';
import 'package:bible_read/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../legal_links.dart';
import '../../services/locale_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../../theme/check_in_sky.dart';
import 'web_auth.dart';

/// What the app is, with the ways in: log in, or create an account (where a
/// visitor can also start without one).
class WebLanding extends StatelessWidget {
  const WebLanding({
    super.key,
    required this.onGetStarted,
    required this.onLogin,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Gutter(child: _header(context)),
              _Gutter(child: _hero(context)),
              _Gutter(child: _features(context)),
              SizedBox(height: _pick(context, 56, 72, 72)),
              _StartToday(onStart: onGetStarted),
              const _Footer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Align(
        heightFactor: 1,
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.gap16,
            children: [
              WebBrand(onTap: () {}),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.gap20,
                children: [
                  TextButton(
                    style: webLinkStyle(context),
                    onPressed: onLogin,
                    child: Text(context.l10n.authSelectionLogIn),
                  ),
                  if (Breakpoints.of(context) != ScreenSize.phone)
                    OutlinedButton(
                      style: webButtonStyle(
                        context,
                        foreground: colors.onSurface,
                        height: 44,
                      ),
                      onPressed: onGetStarted,
                      child: Text(context.l10n.welcomeCreateAccount),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final theme = Theme.of(context);
    final screen = Breakpoints.of(context);
    final phone = screen == ScreenSize.phone;
    final colors = theme.colorScheme;

    final title = Semantics(
      header: true,
      child: Text(
        '${context.l10n.welcomeTitleLine1}${context.l10n.welcomeTitleLine2}',
        style: theme.textTheme.displaySmall?.copyWith(
          fontSize: _pick(context, 44, 68, 80),
          height: 1,
          letterSpacing: -1.6,
        ),
      ),
    );

    final start = FilledButton(
      style: webButtonStyle(context, filled: true, height: 54),
      onPressed: onGetStarted,
      child: Text(context.l10n.welcomeStartReading),
    );
    final login = OutlinedButton(
      style: webButtonStyle(context, foreground: colors.onSurface, height: 54),
      onPressed: onLogin,
      child: Text(
        context.l10n.welcomeHaveAccount,
        textAlign: TextAlign.center,
      ),
    );

    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        title,
        const SizedBox(height: AppSpacing.gap20),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              context.l10n.welcomeDescription,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontSize: phone ? 17 : 20,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.gap32),
        if (phone) ...[
          start,
          const SizedBox(height: AppSpacing.gap12),
          login,
        ] else
          Wrap(
            spacing: AppSpacing.gap12,
            runSpacing: AppSpacing.gap12,
            children: [start, login],
          ),
      ],
    );

    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.rSheet),
      child: Image.asset(
        AppTheme.authHeroAssetPath,
        height: _pick(context, 300, 440, 600),
        width: double.infinity,
        fit: BoxFit.cover,
        alignment: const Alignment(0, 0.64),
        semanticLabel: context.l10n.webPhotoLabel,
      ),
    );

    return switch (screen) {
      ScreenSize.laptop => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 96),
          child: Row(
            children: [
              Expanded(child: words),
              const SizedBox(width: 64),
              Expanded(child: photo),
            ],
          ),
        ),
      _ => Padding(
          padding: EdgeInsets.only(
            top: phone ? 20 : 28,
            bottom: phone ? 56 : 72,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              photo,
              SizedBox(height: phone ? 28 : 36),
              words,
            ],
          ),
        ),
    };
  }

  Widget _features(BuildContext context) {
    final theme = Theme.of(context);
    final screen = Breakpoints.of(context);
    final gap = _pick(context, 16, 16, 24);
    const read = _ReadTodayPanel();
    const group = _GroupPanel();
    const behind = _BehindPanel();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            context.l10n.webLandingSectionTitle,
            style: theme.textTheme.displaySmall?.copyWith(
              fontSize: _pick(context, 32, 42, 48),
              height: 1.1,
              letterSpacing: -0.8,
            ),
          ),
        ),
        SizedBox(height: _pick(context, 24, 24, 36)),
        switch (screen) {
          ScreenSize.phone => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: const [read, group, behind],
            ),
          ScreenSize.tablet => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: [
                read,
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: gap,
                    children: const [
                      Expanded(child: group),
                      Expanded(child: behind),
                    ],
                  ),
                ),
              ],
            ),
          ScreenSize.laptop => IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  const Expanded(child: read),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: gap,
                      children: const [group, behind],
                    ),
                  ),
                ],
              ),
            ),
        },
      ],
    );
  }
}

double _pick(
  BuildContext context,
  double phone,
  double tablet,
  double laptop,
) =>
    switch (Breakpoints.of(context)) {
      ScreenSize.phone => phone,
      ScreenSize.tablet => tablet,
      ScreenSize.laptop => laptop,
    };

/// The page's side margins, and its widest.
class _Gutter extends StatelessWidget {
  const _Gutter({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Breakpoints.maxPageWidth),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: _pick(context, 20, 36, 40),
            ),
            child: child,
          ),
        ),
      );
}

/// One of the three cards about what the app does.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.body,
    required this.child,
    required this.background,
    this.ink,
    this.bodyInk,
    this.border,
    this.minHeight = 0,
  });

  final String title;
  final String body;
  final Widget child;
  final Color background;
  final Color? ink;
  final Color? bodyInk;
  final Color? border;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: EdgeInsets.all(_pick(context, 24, 24, 32)),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.rSheet),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontSize: 28, height: 1.15, color: ink),
                ),
              ),
              const SizedBox(height: AppSpacing.gap8),
              WebMaxWidth(
                400,
                child: Text(
                  body,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 16,
                    color: bodyInk ?? theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          child,
        ],
      ),
    );
  }
}

/// "Say you read today", with the tear-off calendar.
class _ReadTodayPanel extends StatelessWidget {
  const _ReadTodayPanel();

  // The illustration keeps its colours in both themes.
  static const ColorScheme _art = AppTheme.designLightScheme;

  @override
  Widget build(BuildContext context) {
    final scale = _pick(context, 1, 1, 1.4);
    return _Panel(
      title: context.l10n.webLandingReadTitle,
      body: context.l10n.webLandingReadBody,
      background: _art.primary,
      ink: CheckInSky.cream,
      bodyInk: CheckInSky.cream,
      minHeight: _pick(context, 450, 480, 640),
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.gap32),
        child: ExcludeSemantics(
          child: SizedBox(
            height: 296 * scale,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomCenter,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.bottomCenter,
                child: MediaQuery.withNoTextScaling(child: _calendar(context)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _calendar(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final locale = Localizations.localeOf(context).toString();
    String date(String pattern) {
      final text = DateFormat(pattern, locale).format(now);
      return text[0].toUpperCase() + text.substring(1);
    }

    final serif = theme.textTheme.displaySmall?.copyWith(
      color: _art.onSurface,
      height: 1,
    );
    final sans = theme.textTheme.titleMedium?.copyWith(
      color: _art.onSurface,
      fontWeight: FontWeight.w700,
    );

    return SizedBox(
      width: 296,
      height: 296,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 24,
            top: 20,
            width: 220,
            height: 264,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _art.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppSpacing.gap4),
                boxShadow: [
                  BoxShadow(
                    color: _art.shadow.withValues(alpha: 0.3),
                    blurRadius: 40,
                    offset: const Offset(0, 24),
                  ),
                  BoxShadow(
                    color: _art.surfaceDim,
                    spreadRadius: -2,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: _art.surfaceContainerHighest,
                    spreadRadius: -1,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    const SizedBox(height: 78),
                    Text(
                      '284',
                      style: serif?.copyWith(fontSize: 84, letterSpacing: -3),
                    ),
                    const SizedBox(height: AppSpacing.gap8),
                    Text(context.l10n.checkInDaysShownUp(284), style: sans),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 15,
            top: 8,
            width: 238,
            height: 26,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: CheckInSky.ink,
                borderRadius: BorderRadius.circular(AppSpacing.rSmall),
              ),
            ),
          ),
          Positioned(
            left: 196,
            top: 148,
            width: 104,
            height: 128,
            child: Transform.rotate(
              angle: 9 * 3.14159265 / 180,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: CheckInSky.flood[1],
                  borderRadius: BorderRadius.circular(AppSpacing.gap4),
                  boxShadow: [
                    BoxShadow(
                      color: _art.shadow.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topCenter,
                  child: Column(
                    children: [
                      const SizedBox(height: 14),
                      Text(date('EEEE'), style: sans?.copyWith(fontSize: 12)),
                      const SizedBox(height: AppSpacing.gap6),
                      Text(
                        '${now.day}',
                        style: serif?.copyWith(fontSize: 60, letterSpacing: -2),
                      ),
                      const SizedBox(height: AppSpacing.gap8),
                      Text(date('MMMM'), style: sans?.copyWith(fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Read with your group": three made-up readers.
class _GroupPanel extends StatelessWidget {
  const _GroupPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final chapter = localizeBibleReference(
      'Luke 14',
      Localizations.localeOf(context).languageCode,
    );
    final names = [
      context.l10n.webLandingNameElias,
      context.l10n.webLandingNameNaomi,
      context.l10n.webLandingNameRuth,
    ];
    return _Panel(
      title: context.l10n.webLandingGroupTitle,
      body: context.l10n.webLandingGroupBody,
      background: colors.surfaceContainerLowest,
      border: AppColors.of(context).border,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.gap16),
        child: Column(
          children: [
            for (final (i, name) in names.indexed) ...[
              if (i > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap12),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: colors.surfaceContainerHighest,
                        child: Text(
                          name[0],
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.gap12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: theme.textTheme.labelLarge),
                          Text(chapter, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.check_rounded,
                      size: AppSpacing.iconMd,
                      color: colors.primary,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Fall behind, and come back": a made-up plan two readings behind.
class _BehindPanel extends StatelessWidget {
  const _BehindPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return _Panel(
      title: context.l10n.webLandingBehindTitle,
      body: context.l10n.webLandingBehindBody,
      background: colors.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.gap24),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.gap16),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppSpacing.rInset),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.gap12,
                children: [
                  Text(
                    context.l10n.webLandingPlanName,
                    style: theme.textTheme.labelLarge,
                  ),
                  Text(
                    context.l10n.catchUpReadingsBehind(2),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 13,
                      color: colors.onTertiaryContainer,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap12),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: 0.81,
                  minHeight: 8,
                  color: colors.primary,
                  backgroundColor: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.gap4),
                ),
              ),
              const SizedBox(height: AppSpacing.gap8),
              Text(
                context.l10n.webLandingProgress,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sunrise at the foot of the page. A morning sky in both themes.
class _StartToday extends StatelessWidget {
  const _StartToday({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sun = _pick(context, 300, 460, 460);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: CheckInSky.dawn,
          stops: [0, 0.38, 0.7, 1],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: _pick(context, 56, 72, 72)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap20),
              child: Column(
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      context.l10n.webLandingStartTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontSize: _pick(context, 32, 42, 48),
                        height: 1.1,
                        letterSpacing: -0.8,
                        color: CheckInSky.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Text(
                      context.l10n.webLandingCodeBody,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontSize: 17, color: CheckInSky.ink),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap24),
                  FilledButton(
                    style: webButtonStyle(context, filled: true, height: 54)
                        .copyWith(
                      backgroundColor:
                          const WidgetStatePropertyAll(CheckInSky.ink),
                      foregroundColor:
                          const WidgetStatePropertyAll(CheckInSky.cream),
                      side: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.focused)
                            ? const BorderSide(
                                color: CheckInSky.buttonFill,
                                width: 3,
                              )
                            : BorderSide.none,
                      ),
                    ),
                    onPressed: onStart,
                    child: Text(context.l10n.welcomeStartReading),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.gap40),
            // The upper half of the sun.
            ExcludeSemantics(
              child: SizedBox(
                width: sun,
                height: sun / 2,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    maxHeight: sun,
                    child: Container(
                      width: sun,
                      height: sun,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: CheckInSky.ink, width: 4),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: CheckInSky.sun,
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
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spanish = Localizations.localeOf(context).languageCode == 'es';

    Widget link(String label, VoidCallback onPressed) => TextButton(
          style: webLinkStyle(context, color: CheckInSky.cream),
          onPressed: onPressed,
          child: Text(label),
        );
    Widget page(String label, String url) => link(
          label,
          () => unawaited(launchUrl(Uri.parse(url))),
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: CheckInSky.night[2],
        border: const Border(top: BorderSide(color: CheckInSky.ink, width: 4)),
      ),
      child: _Gutter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap20),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.gap12,
              runSpacing: AppSpacing.gap8,
              children: [
                Text(
                  'Bible Read',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontSize: 18, color: CheckInSky.cream),
                ),
                Wrap(
                  spacing: AppSpacing.gap16,
                  children: [
                    page(context.l10n.signupPrivacyPolicy, LegalLinks.privacy),
                    page(context.l10n.signupTermsOfService, LegalLinks.terms),
                    page(context.l10n.settingsSupport, LegalLinks.support),
                    page(
                      context.l10n.settingsDeleteAccount,
                      LegalLinks.deleteAccount,
                    ),
                    link(
                      spanish
                          ? context.l10n.webLanguageEnglish
                          : context.l10n.webLanguageSpanish,
                      () => unawaited(
                        LocaleService.set(Locale(spanish ? 'en' : 'es')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
