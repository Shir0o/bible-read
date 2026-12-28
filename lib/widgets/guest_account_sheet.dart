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
import '../theme/breakpoints.dart';
import 'animated_page_route.dart';
import 'app_bottom_sheet.dart';
import 'auth/apple_sign_in_button.dart';
import 'auth/web_auth.dart';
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

  Widget sheet(BuildContext _) => GuestAccountSheet(
        auth: auth,
        firestore: firestore,
        accountLinkingService: linkingService,
        googleSignInProvider: googleSignInProvider,
        appleSignInService: appleSignInService,
        vibrationService: vibrationService,
      );

  // In a wide browser window it is a centred popup rather than a sheet.
  final popup = Breakpoints.web && Breakpoints.of(context) != ScreenSize.phone;
  final result = popup
      ? await showDialog<dynamic>(
          context: context,
          barrierColor: AppColors.of(context).scrim,
          builder: (dialogContext) => Dialog(
            insetPadding: const EdgeInsets.all(AppSpacing.gap16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.rSheet),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: sheet(dialogContext),
            ),
          ),
        )
      : await showAppSheet<dynamic>(context: context, builder: sheet);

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
        // Android reports some setup errors, such as a missing signing
        // fingerprint, as a cancel, so record these too.
        ErrorLogger.log(e, st);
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

  /// Replaces the sheet with a full page.
  void _open(Widget page) {
    Navigator.of(context).pop();
    Navigator.of(context).push(animatedPageRoute(page));
  }

  void _openLogin() => _open(
        LoginPage(
          auth: widget.auth,
          firestore: widget.firestore,
          googleSignInProvider: widget.googleSignInProvider,
          vibrationService: widget.vibrationService,
        ),
      );

  void _openSignUp() => _open(
        SignupPage(
          auth: widget.auth,
          firestore: widget.firestore,
          googleSignInProvider: widget.googleSignInProvider,
        ),
      );

  Widget _buildWeb(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final padding = Breakpoints.of(context) == ScreenSize.phone
        ? const EdgeInsets.fromLTRB(20, 16, 20, 28)
        : const EdgeInsets.all(AppSpacing.gap32);

    return SingleChildScrollView(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.l10n.guestSheetTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontSize: 26,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: Icon(Icons.close, color: colorScheme.onSurfaceVariant),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap8),
          Text(
            context.l10n.guestSheetBody,
            style: theme.textTheme.bodyLarge?.copyWith(fontSize: 16),
          ),
          const SizedBox(height: AppSpacing.gap24),
          WebProviderButton(
            icon: const FaIcon(FontAwesomeIcons.google, size: 20),
            label: context.l10n.accountContinueWithGoogle,
            busy: _isSigningIn,
            onPressed: _isSigningIn ? null : _handleGoogleSignIn,
          ),
          if (widget.appleSignInService.isSupported) ...[
            const SizedBox(height: AppSpacing.gap12),
            AppleSignInButton(
              service: widget.appleSignInService,
              onPressed: _handleAppleSignIn,
            ),
          ],
          const SizedBox(height: AppSpacing.gap12),
          OutlinedButton(
            style: webButtonStyle(context, foreground: colorScheme.primary),
            onPressed: _openLogin,
            child: Text(
              context.l10n.guestSheetSignInWithEmail,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.gap12),
          WebSubmitButton(
            label: context.l10n.guestSheetCreateWithEmail,
            onPressed: _openSignUp,
          ),
          const SizedBox(height: AppSpacing.gap16),
          Text(
            context.l10n.guestSheetPreserved,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.gap12),
          const LegalConsentLine(textAlign: TextAlign.start),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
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
              onPressed: _openLogin,
              icon: const Icon(Icons.mail_outline, size: 20),
              label: Text(context.l10n.guestSheetSignInWithEmail),
            ),
          ),
          const SizedBox(height: AppSpacing.gap8),
          Center(
            child: TextButton(
              onPressed: _openSignUp,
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
