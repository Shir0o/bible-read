import 'dart:async';

import 'package:bible_read/l10n/l10n.dart';
import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/signup_page.dart';
import 'package:bible_read/services/apple_sign_in_service.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/google_sign_in_factory.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/services/web_sign_in.dart';
import 'package:bible_read/widgets/animated_page_route.dart';
import 'package:bible_read/widgets/auth/apple_sign_in_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../widgets/auth/auth_background.dart';
import '../widgets/notice_at_collection.dart';
import '../widgets/legal_consent_line.dart';

class AuthSelectionPage extends StatefulWidget {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final GoogleSignIn Function() googleSignInProvider;
  final AppleSignInService appleSignInService;
  final VibrationService vibrationService;
  final Widget Function(BuildContext)? mainPageBuilder;

  AuthSelectionPage({
    super.key,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn Function()? googleSignInProvider,
    AppleSignInService? appleSignInService,
    VibrationService? vibrationService,
    this.mainPageBuilder,
  })  : auth = auth ?? FirebaseAuth.instance,
        firestore = firestore ?? FirebaseFirestore.instance,
        googleSignInProvider = googleSignInProvider ?? createGoogleSignIn,
        appleSignInService = appleSignInService ??
            DefaultAppleSignInService(
              auth: auth,
              firestore: firestore,
            ),
        vibrationService = vibrationService ?? const VibrationService();

  @override
  State<AuthSelectionPage> createState() => _AuthSelectionPageState();
}

class _AuthSelectionPageState extends State<AuthSelectionPage> {
  bool _isSigningIn = false;

  Future<void> _handleGoogleSignIn() async {
    if (_isSigningIn) return;

    setState(() {
      _isSigningIn = true;
    });

    unawaited(widget.vibrationService.lightImpact());

    try {
      if (kIsWeb) {
        await signInWithGooglePopup(
          auth: widget.auth,
          firestore: widget.firestore,
        );
      } else {
        final GoogleSignIn googleSignIn = widget.googleSignInProvider();
        final GoogleSignInAccount account = await googleSignIn.authenticate();

        final GoogleSignInAuthentication auth = account.authentication;
        final credential = GoogleAuthProvider.credential(idToken: auth.idToken);

        await widget.auth.signInWithCredential(credential);
      }
    } catch (error, st) {
      if (error is GoogleSignInException &&
          error.code == GoogleSignInExceptionCode.canceled) {
        // Android reports some setup errors, such as a missing signing
        // fingerprint, as a cancel, so record these too.
        ErrorLogger.log(error, st);
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            SnackBar(content: Text(context.l10n.authSelectionCancelled)),
          );
        }
      } else {
        if (kDebugMode) {
          debugPrint('Sign in failed: $error');
        }
        ErrorLogger.log(error, st);
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
            SnackBar(content: Text(context.l10n.accountSomethingWentWrong)),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_isSigningIn) return;

    setState(() {
      _isSigningIn = true;
    });

    unawaited(widget.vibrationService.lightImpact());

    try {
      final credential = await widget.appleSignInService.signIn();
      if (credential == null) {
        // User cancelled Apple sign-in
        return;
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
          SnackBar(content: Text(context.l10n.accountSomethingWentWrong)),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;

        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.gap24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Title
                      Text(
                        context.l10n.authSelectionTitle,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: colorScheme.onSurface,
                          shadows: [
                            Shadow(
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                              color: colorScheme.scrim.withValues(alpha: 0.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap8),

                      // Description
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.gap16),
                        child: Text(
                          context.l10n.authSelectionBody,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap16),

                      // Notice at Collection before social sign-in
                      const NoticeAtCollection(showTerms: false),
                      const SizedBox(height: AppSpacing.gap16),
                      if (widget.appleSignInService.isSupported) ...[
                        AppleSignInButton(
                          service: widget.appleSignInService,
                          onPressed: _handleAppleSignIn,
                        ),
                        const SizedBox(height: AppSpacing.gap12),
                      ],

                      // Continue with Google Button
                      SizedBox(
                        height: 56,
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _handleGoogleSignIn,
                          child: _isSigningIn
                              ? SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: CircularProgressIndicator(
                                    // token-exempt: button submitting
                                    strokeWidth: 2,
                                    color: colorScheme.onSurface,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const FaIcon(FontAwesomeIcons.google,
                                        size: 20),
                                    const SizedBox(width: AppSpacing.gap12),
                                    Flexible(
                                      child: Text(
                                        context.l10n.accountContinueWithGoogle,
                                        style: textTheme.titleSmall,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap12),

                      // Sign up with email Button
                      SizedBox(
                        height: 56,
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () {
                            unawaited(widget.vibrationService.mediumImpact());
                            Navigator.of(context).push(
                              animatedPageRoute(
                                SignupPage(
                                  auth: widget.auth,
                                  firestore: widget.firestore,
                                  googleSignInProvider:
                                      widget.googleSignInProvider,
                                  mainPageBuilder: widget.mainPageBuilder,
                                ),
                              ),
                            );
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.mail_outline, size: 24),
                              const SizedBox(width: AppSpacing.gap12),
                              Flexible(
                                child: Text(
                                  context.l10n.authSelectionSignUpWithEmail,
                                  // The theme's titleSmall carries its own color, which
                                  // would override the button's onPrimary foreground.
                                  style: textTheme.titleSmall?.copyWith(
                                    color: colorScheme.onPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap16),
                      const LegalConsentLine(),
                      const SizedBox(height: AppSpacing.gap32),

                      // Login Link
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              context.l10n.authSelectionHaveAccount,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              unawaited(widget.vibrationService.lightImpact());
                              Navigator.of(context).push(
                                animatedPageRoute(
                                  LoginPage(
                                    auth: widget.auth,
                                    googleSignInProvider:
                                        widget.googleSignInProvider,
                                  ),
                                ),
                              );
                            },
                            borderRadius:
                                BorderRadius.circular(AppSpacing.rSmall),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.gap8,
                                vertical: AppSpacing.gap4,
                              ),
                              child: Text(
                                context.l10n.authSelectionLogIn,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Bottom Padding
                      const SizedBox(height: AppSpacing.gap32),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
