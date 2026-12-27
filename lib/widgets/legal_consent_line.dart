import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../legal_links.dart';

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
          TextSpan(
            text: context.l10n.signupTermsOfService,
            style: linkStyle,
            recognizer: _termsRecognizer,
          ),
          TextSpan(text: context.l10n.signupTermsAnd),
          TextSpan(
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
