import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import '../../services/join_code_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../auth/web_auth.dart';
import '../legal_consent_line.dart';
import '../nav_glyphs.dart';
import 'web_page.dart';

/// The website's front page for a signed-out visitor who followed an invite
/// link: the code they were sent, and the ways to sign in.
class InviteWelcome extends StatelessWidget {
  const InviteWelcome({
    super.key,
    required this.code,
    required this.onCreateAccount,
    required this.onLogin,
  });

  final String code;
  final VoidCallback onCreateAccount;
  final VoidCallback onLogin;

  static const double _formWidth = 420;

  /// Only phones and tablets can have the app.
  static bool get _hasApp =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Widget build(BuildContext context) {
    final size = Breakpoints.of(context);
    const hero = DecorationImage(
      image: AssetImage(AppTheme.authHeroAssetPath),
      fit: BoxFit.cover,
      alignment: Alignment(0, 0.24),
    );

    final Widget body;
    if (size == ScreenSize.laptop) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: WebMaxWidth(
                      _formWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: AppSpacing.gap24),
                          _wordmark(context),
                          const Spacer(),
                          ..._form(context, size),
                          const Spacer(),
                          // Balances the wordmark, so the form sits mid-page.
                          const SizedBox(height: AppSpacing.gap40),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Expanded(
            child: DecoratedBox(decoration: BoxDecoration(image: hero)),
          ),
        ],
      );
    } else {
      body = CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The photograph takes the height the form leaves over.
                Expanded(
                  child: Container(
                    constraints: BoxConstraints(
                      minHeight: size == ScreenSize.phone ? 148 : 300,
                    ),
                    decoration: const BoxDecoration(image: hero),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gap20,
                    AppSpacing.gap24,
                    AppSpacing.gap20,
                    AppSpacing.gap32,
                  ),
                  child: Center(
                    child: WebMaxWidth(
                      _formWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _wordmark(context),
                          const SizedBox(height: AppSpacing.gap32),
                          ..._form(context, size),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return WebControls(
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(child: body),
      ),
    );
  }

  Widget _wordmark(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.gap12,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BookGlyph(color: theme.colorScheme.onSurface),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Bible Read',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(fontSize: 21),
              ),
            ),
          ],
        ),
        const WebLanguageSwitch(),
      ],
    );
  }

  List<Widget> _form(BuildContext context, ScreenSize size) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dim = theme.textTheme.bodyLarge?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    return [
      Semantics(
        header: true,
        child: Text(
          l10n.webInviteTitle,
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: switch (size) {
              ScreenSize.phone => 36,
              ScreenSize.tablet => 46,
              ScreenSize.laptop => 52,
            },
            height: 1.08,
            letterSpacing: -0.6,
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.gap16),
      Text(l10n.webInviteBody, style: dim?.copyWith(fontSize: 16)),
      const SizedBox(height: AppSpacing.gap24),
      WebCard(
        padding: const EdgeInsets.all(AppSpacing.gap20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.gap12,
              runSpacing: AppSpacing.gap8,
              children: [
                Text(l10n.webInviteYourCode, style: dim),
                SelectableText(
                  code,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 26,
                    letterSpacing: 3,
                  ),
                ),
              ],
            ),
            if (_hasApp)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: webLinkStyle(context),
                  // In this tab: a new one would be left behind, blank.
                  onPressed: () => unawaited(
                    launchUrl(
                      JoinCodeService.appLink(code),
                      webOnlyWindowName: '_self',
                    ),
                  ),
                  icon: const Icon(
                    Icons.open_in_new,
                    size: AppSpacing.iconSm,
                  ),
                  label: Text(l10n.webInviteOpenApp),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.gap24),
      FilledButton(
        style: WebButtons.filled(context),
        onPressed: onCreateAccount,
        child: Text(l10n.welcomeCreateAccount, textAlign: TextAlign.center),
      ),
      const SizedBox(height: AppSpacing.gap12),
      OutlinedButton(
        style: WebButtons.outlined(context, height: 54).copyWith(
          foregroundColor: WidgetStatePropertyAll(colorScheme.onSurface),
        ),
        onPressed: onLogin,
        child: Text(l10n.welcomeHaveAccount, textAlign: TextAlign.center),
      ),
      const SizedBox(height: AppSpacing.gap16),
      const LegalConsentLine(),
    ];
  }
}
