import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../legal_links.dart';
import 'legal_consent_line.dart';

/// California Notice at Collection summary with links to the Privacy Policy
/// and Terms of Service, shown before guest and social sign-in.
class NoticeAtCollection extends StatefulWidget {
  const NoticeAtCollection({
    super.key,
    this.showTerms = true,
    this.brief = false,
    this.textAlign = TextAlign.center,
  });

  /// True where the notice has to fit on one screen with the sign-in buttons.
  final bool brief;

  final TextAlign textAlign;

  /// False where a [LegalConsentLine] on the same screen already links the
  /// Terms of Service. The Privacy Policy link always stays.
  final bool showTerms;

  @override
  State<NoticeAtCollection> createState() => _NoticeAtCollectionState();
}

class _NoticeAtCollectionState extends State<NoticeAtCollection> {
  late final TapGestureRecognizer _privacyRecognizer;
  late final TapGestureRecognizer _termsRecognizer;

  @override
  void initState() {
    super.initState();
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => unawaited(_launchUrl(LegalLinks.privacy));
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => unawaited(_launchUrl(LegalLinks.terms));
  }

  @override
  void dispose() {
    _privacyRecognizer.dispose();
    _termsRecognizer.dispose();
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
    final linkStyle = baseStyle?.copyWith(
      color: colorScheme.primary,
      decoration: TextDecoration.underline,
    );

    // Text.rich (not RichText) so the notice follows the system text size.
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(
            text: context.l10n.noticeAtCollectionTitle,
            style: baseStyle?.copyWith(fontWeight: FontWeight.w600),
          ),
          TextSpan(
            text: widget.brief
                ? context.l10n.noticeAtCollectionBriefBody
                : context.l10n.noticeAtCollectionBody,
          ),
          legalLinkSpan(
            text: context.l10n.signupPrivacyPolicy,
            style: linkStyle,
            recognizer: _privacyRecognizer,
          ),
          if (widget.showTerms) ...[
            TextSpan(text: context.l10n.signupTermsAnd),
            legalLinkSpan(
              text: context.l10n.signupTermsOfService,
              style: linkStyle,
              recognizer: _termsRecognizer,
            ),
          ],
          TextSpan(text: context.l10n.signupTermsSuffix),
        ],
      ),
      textAlign: widget.textAlign,
    );
  }
}
