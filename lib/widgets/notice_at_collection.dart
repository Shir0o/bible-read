import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../legal_links.dart';

/// California Notice at Collection summary with links to the Privacy Policy
/// and Terms of Service, shown before guest and social sign-in.
class NoticeAtCollection extends StatefulWidget {
  const NoticeAtCollection({super.key});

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
            text: 'Notice at Collection: ',
            style: baseStyle?.copyWith(fontWeight: FontWeight.w600),
          ),
          const TextSpan(
            text: 'We collect your reading activity and diagnostic data to run '
                'the app. If you sign in with Google, Apple, or email, we also '
                'receive your name, email, and profile photo. We do not sell '
                'your personal information. ',
          ),
          TextSpan(
            text: 'Privacy Policy',
            style: linkStyle,
            recognizer: _privacyRecognizer,
          ),
          const TextSpan(text: ' and '),
          TextSpan(
            text: 'Terms of Service',
            style: linkStyle,
            recognizer: _termsRecognizer,
          ),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
