import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../pages/login_page.dart';
import '../pages/signup_page.dart';
import '../services/account_linking_service.dart';
import '../services/apple_sign_in_service.dart';
import '../services/error_logger.dart';
import '../services/google_sign_in_factory.dart';
import '../services/vibration_service.dart';
import '../services/web_sign_in.dart';
import '../theme/app_theme.dart';
import 'animated_page_route.dart';
import 'app_bottom_sheet.dart';
import 'auth/apple_sign_in_button.dart';
import 'legal_consent_line.dart';

/// Displays the Sanctuary Liturgy modal sheet prompting guest readers to sign in
/// or link an account when accessing social surfaces.
Future<T?> showGuestAccountSheet<T>(
  BuildContext context, {
  FirebaseAuth? auth,
  FirebaseFirestore? firestore,
  AccountLinkingService? accountLinkingService,
  GoogleSignIn Function()? googleSignInProvider,
  AppleSignInService? appleSignInService,
  VibrationService? vibrationService,
}) async {
  final linkingService = accountLinkingService ??
      AccountLinkingService(
        auth: auth ?? FirebaseAuth.instance,
        firestore: firestore ?? FirebaseFirestore.instance,
      );

  final result = await showAppSheet<dynamic>(
    context: context,
    builder: (sheetContext) => GuestAccountSheet(
      auth: auth,
      firestore: firestore,
      accountLinkingService: linkingService,
      googleSignInProvider: googleSignInProvider,
      appleSignInService: appleSignInService,
      vibrationService: vibrationService,
    ),
  );

  return result as T?;
}

/// Sanctuary Liturgy bottom sheet explaining the benefits of creating or linking
/// an account while preserving local reading streaks and history.
class GuestAccountSheet extends StatefulWidget {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final AccountLinkingService accountLinkingService;
  final GoogleSignIn Function() googleSignInProvider;
  final AppleSignInService appleSignInService;
  final VibrationService vibrationService;

  GuestAccountSheet({
    super.key,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    AccountLinkingService? accountLinkingService,
    GoogleSignIn Function()? googleSignInProvider,
    AppleSignInService? appleSignInService,
    VibrationService? vibrationService,
  })  : auth = auth ?? FirebaseAuth.instance,
        firestore = firestore ?? FirebaseFirestore.instance,
        accountLinkingService = accountLinkingService ??
            AccountLinkingService(
              auth: auth ?? FirebaseAuth.instance,
              firestore: firestore ?? FirebaseFirestore.instance,
            ),
        googleSignInProvider = googleSignInProvider ?? createGoogleSignIn,
        appleSignInService = appleSignInService ??
            DefaultAppleSignInService(
              auth: auth ?? FirebaseAuth.instance,
              firestore: firestore ?? FirebaseFirestore.instance,
            ),
        vibrationService = vibrationService ?? const VibrationService();

  @override
  State<GuestAccountSheet> createState() => _GuestAccountSheetState();
}

class _GuestAccountSheetState extends State<GuestAccountSheet> {
  bool _isSigningIn = false;

  Future<void> _handleGoogleSignIn() async {
    if (_isSigningIn) return;
    setState(() => _isSigningIn = true);
    unawaited(widget.vibrationService.lightImpact());

    try {
      if (kIsWeb) {
        await signInWithGooglePopup(
          auth: widget.auth,
          firestore: widget.firestore,
        );
      } else {
        final googleSignIn = widget.googleSignInProvider();
        final account = await googleSignIn.authenticate();
        final auth = account.authentication;
        final credential = GoogleAuthProvider.credential(idToken: auth.idToken);

        final currentUser = widget.auth.currentUser;
        if (currentUser != null && currentUser.isAnonymous) {
          await widget.accountLinkingService.linkCredential(credential);
        } else {
          await widget.auth.signInWithCredential(credential);
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e, st) {
      if (e is GoogleSignInException &&
          e.code == GoogleSignInExceptionCode.canceled) {
        // User cancelled, do nothing.
      } else {
        ErrorLogger.log(e, st);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.accountSignInFailed)),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSigningIn = false);
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_isSigningIn) return;
    setState(() => _isSigningIn = true);
    unawaited(widget.vibrationService.lightImpact());

    try {
      final appleCred = await widget.appleSignInService.getCredential();
      if (appleCred != null) {
        final currentUser = widget.auth.currentUser;
        if (currentUser != null && currentUser.isAnonymous) {
          await widget.accountLinkingService.linkCredential(appleCred);
          if (mounted) {
            Navigator.of(context).pop();
          }
          return;
        } else {
          await widget.auth.signInWithCredential(appleCred);
          if (mounted) {
            Navigator.of(context).pop();
          }
          return;
        }
      } else {
        final credential = await widget.appleSignInService.signIn();
        if (credential != null && mounted) {
          Navigator.of(context).pop();
        }
      }
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.accountSignInFailed)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSigningIn = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.hPadding,
        AppSpacing.gap12,
        AppSpacing.hPadding,
        AppSpacing.gap32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.people_alt_outlined,
                color: colorScheme.primary,
                size: 26,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.gap16),
          Text(
            context.l10n.guestSheetTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontFamily: AppTheme.fontSerif,
              fontWeight: FontWeight.w500,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.gap8),
          Text(
            context.l10n.guestSheetBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.gap16),
          const LegalConsentLine(),
          const SizedBox(height: AppSpacing.gap16),
          if (widget.appleSignInService.isSupported) ...[
            AppleSignInButton(
              service: widget.appleSignInService,
              onPressed: _handleAppleSignIn,
            ),
            const SizedBox(height: AppSpacing.gap12),
          ],
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: _isSigningIn ? null : _handleGoogleSignIn,
              child: _isSigningIn
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        // token-exempt: button submitting
                        strokeWidth: 2,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const FaIcon(FontAwesomeIcons.google, size: 18),
                        const SizedBox(width: AppSpacing.gap12),
                        Text(
                          context.l10n.accountContinueWithGoogle,
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.gap12),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  animatedPageRoute(
                    LoginPage(
                      auth: widget.auth,
                      firestore: widget.firestore,
                      googleSignInProvider: widget.googleSignInProvider,
                      vibrationService: widget.vibrationService,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.mail_outline, size: 20),
              label: Text(context.l10n.guestSheetSignInWithEmail),
            ),
          ),
          const SizedBox(height: AppSpacing.gap8),
          Center(
            child: TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  animatedPageRoute(
                    SignupPage(
                      auth: widget.auth,
                      firestore: widget.firestore,
                      googleSignInProvider: widget.googleSignInProvider,
                    ),
                  ),
                );
              },
              child: Text(
                context.l10n.guestSheetCreateWithEmail,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.gap16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline,
                size: 14,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.gap6),
              Flexible(
                child: Text(
                  context.l10n.guestSheetPreserved,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
