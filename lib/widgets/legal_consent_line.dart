import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../legal_links.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'focus_ring_ink_well.dart';

/// A link inside a sentence. In the apps it is a tappable run of text. A text
/// run cannot take keyboard focus, so the website makes it a control.
InlineSpan legalLinkSpan({
  required String text,
  required TextStyle? style,
  required TapGestureRecognizer recognizer,
}) {
  if (!Breakpoints.web) {
    return TextSpan(text: text, style: style, recognizer: recognizer);
  }
  return WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: Semantics(
      link: true,
      child: Material(
        type: MaterialType.transparency,
        child: FocusRingInkWell(
          onTap: recognizer.onTap!,
          borderRadius: BorderRadius.circular(AppSpacing.gap4),
          child: Padding(
            // Room for the focus ring beside the letters.
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap2),
            // The line around it already scales its widgets with the text.
            child: Text(text, style: style, textScaler: TextScaler.noScaling),
          ),
        ),
      ),
    ),
  );
}

/// The 13+ confirmation and agreement to the Terms of Service and Privacy
/// Policy, shown beside every button that creates or signs in to an account.
class LegalConsentLine extends StatefulWidget {
  const LegalConsentLine({super.key, this.textAlign = TextAlign.center});

  final TextAlign textAlign;

  @override
  State<LegalConsentLine> createState() => _LegalConsentLineState();
}

class _LegalConsentLineState extends State<LegalConsentLine> {
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => unawaited(_launchUrl(LegalLinks.terms));
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => unawaited(_launchUrl(LegalLinks.privacy));
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  Future<void> _launchUrl(String url) async {
    await launchUrl(Uri.parse(url));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final baseStyle = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final linkStyle = textTheme.bodySmall?.copyWith(
      color: colorScheme.primary,
      decoration: TextDecoration.underline,
    );

    // Text.rich (not RichText) so the line follows the system text size.
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: context.l10n.signupTermsPrefix),
          legalLinkSpan(
            text: context.l10n.signupTermsOfService,
            style: linkStyle,
            recognizer: _termsRecognizer,
          ),
          TextSpan(text: context.l10n.signupTermsAnd),
          legalLinkSpan(
            text: context.l10n.signupPrivacyPolicy,
            style: linkStyle,
            recognizer: _privacyRecognizer,
          ),
          TextSpan(text: context.l10n.signupTermsSuffix),
        ],
      ),
      textAlign: widget.textAlign,
    );
  }
}
