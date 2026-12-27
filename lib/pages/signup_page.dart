import 'dart:async';

import 'package:bible_read/l10n/l10n.dart';
import 'package:bible_read/pages/login_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/google_sign_in_factory.dart';
import 'package:bible_read/services/private_user_data_service.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/services/web_sign_in.dart';
import 'package:bible_read/widgets/animated_page_route.dart';
import 'package:bible_read/widgets/success_animation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../legal_links.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter/gestures.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/auth/auth_background.dart';

class SignupPage extends StatefulWidget {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final GoogleSignIn Function() googleSignInProvider;
  final VibrationService vibrationService;
  final Widget Function(BuildContext)? mainPageBuilder;

  SignupPage({
    super.key,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn Function()? googleSignInProvider,
    VibrationService? vibrationService,
    this.mainPageBuilder,
  })  : auth = auth ?? FirebaseAuth.instance,
        firestore = firestore ?? FirebaseFirestore.instance,
        googleSignInProvider = googleSignInProvider ?? createGoogleSignIn,
        vibrationService = vibrationService ?? const VibrationService();

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isPasswordVisible = false;
  bool _loading = false;
  bool _isGoogleSigningIn = false;

  late TapGestureRecognizer _termsRecognizer;
  late TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => _launchUrl(LegalLinks.terms);
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => _launchUrl(LegalLinks.privacy);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    return RegExp(
      r"^[a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9-]+\.[a-zA-Z]+$",
    ).hasMatch(email);
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return context.l10n.loginFillAllFields;
    }
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return context.l10n.loginFillAllFields;
    }
    if (!_isValidEmail(value.trim())) {
      return context.l10n.accountInvalidEmail;
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return context.l10n.loginFillAllFields;
    }
    if (value.length < 6) {
      return context.l10n.signupPasswordTooShort;
    }
    return null;
  }

  Future<void> _handleSignupError(Object error, StackTrace stackTrace) async {
    await ErrorLogger.log(error, stackTrace);
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.signupFormFailed)),
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri);
  }

  Future<void> _submit() async {
    if (_loading || _isGoogleSigningIn) return;

    if (!_formKey.currentState!.validate()) {
      final name = _nameController.text.trim();
      final email = _emailController.text.trim();
      final password = _passwordController.text;

      ScaffoldMessenger.of(context).clearSnackBars();

      final nameError = _validateName(name);
      final emailError = _validateEmail(email);
      final passwordError = _validatePassword(password);

      if (nameError != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(nameError)));
      } else if (emailError != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(emailError)));
      } else if (passwordError != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(passwordError)));
      }
      return;
    }

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _loading = true;
    });

    unawaited(widget.vibrationService.mediumImpact());

    try {
      final credential = await widget.auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw FirebaseAuthException(
          code: 'missing-user',
          message: 'Auth returned a null user after sign up.',
        );
      }

      await user.updateDisplayName(name);

      await widget.firestore.collection('users').doc(user.uid).set({
        'name': name,
      });
      await PrivateUserDataService(firestore: widget.firestore)
          .saveEmail(user.uid, user.email);

      if (mounted) {
        unawaited(
          SuccessAnimation.show(
            context,
            vibrationService: widget.vibrationService,
          ),
        );

        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: widget.mainPageBuilder ?? (_) => MainPage(),
          ),
          (route) => false,
        );
      }
    } catch (e, st) {
      await _handleSignupError(e, st);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_loading || _isGoogleSigningIn) return;

    setState(() {
      _isGoogleSigningIn = true;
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

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: widget.mainPageBuilder ?? (_) => MainPage(),
          ),
          (route) => false,
        );
      }
    } catch (error, st) {
      if (error is GoogleSignInException &&
          error.code == GoogleSignInExceptionCode.canceled) {
        if (mounted) {
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
              SnackBar(content: Text(context.l10n.authSelectionCancelled)));
        }
      } else {
        if (kDebugMode) {
          debugPrint('Sign in failed: $error');
        }
        ErrorLogger.log(error, st);
        if (mounted) {
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
              SnackBar(content: Text(context.l10n.accountSomethingWentWrong)));
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGoogleSigningIn = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackground(
      dimHero: true,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;

        const inputDecoration = InputDecoration();

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(AppSpacing.gap16),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back,
                        color: colorScheme.onSurface,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        context.l10n.loginSignUp,
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48), // Balance the back button
                  ],
                ),
              ),

              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.gap24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpacing.gap16),
                    Text(
                      context.l10n.signupTitle,
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gap8),
                    Text(
                      context.l10n.signupSubtitle,
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.gap32),

                    // Form
                    Form(
                      key: _formKey,
                      child: AutofillGroup(
                        child: Column(
                          children: [
                            // Full Name
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _nameController,
                              builder: (context, value, child) {
                                return TextFormField(
                                  controller: _nameController,
                                  style: textTheme.bodyLarge?.copyWith(
                                    color: colorScheme.onSurface,
                                  ),
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [AutofillHints.name],
                                  textInputAction: TextInputAction.next,
                                  decoration: inputDecoration.copyWith(
                                    labelText: context.l10n.signupFullName,
                                    suffixIcon: value.text.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear),
                                            tooltip:
                                                context.l10n.signupClearName,
                                            onPressed: () {
                                              _nameController.clear();
                                            },
                                          )
                                        : null,
                                  ),
                                  validator: _validateName,
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.gap20),

                            // Email
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _emailController,
                              builder: (context, value, child) {
                                return TextFormField(
                                  key: const Key('signupEmailField'),
                                  controller: _emailController,
                                  style: textTheme.bodyLarge?.copyWith(
                                    color: colorScheme.onSurface,
                                  ),
                                  keyboardType: TextInputType.emailAddress,
                                  autofillHints: const [AutofillHints.email],
                                  textInputAction: TextInputAction.next,
                                  decoration: inputDecoration.copyWith(
                                    labelText: context.l10n.accountEmailLabel,
                                    suffixIcon: value.text.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear),
                                            tooltip:
                                                context.l10n.loginClearEmail,
                                            onPressed: () {
                                              _emailController.clear();
                                            },
                                          )
                                        : null,
                                  ),
                                  validator: _validateEmail,
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.gap20),

                            // Password
                            TextFormField(
                              key: const Key('signupPasswordField'),
                              controller: _passwordController,
                              style: textTheme.bodyLarge?.copyWith(
                                color: colorScheme.onSurface,
                              ),
                              obscureText: !_isPasswordVisible,
                              autofillHints: const [AutofillHints.newPassword],
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              decoration: inputDecoration.copyWith(
                                labelText: context.l10n.accountPasswordLabel,
                                suffixIcon: IconButton(
                                  tooltip: _isPasswordVisible
                                      ? context.l10n.accountHidePassword
                                      : context.l10n.accountShowPassword,
                                  icon: Icon(
                                    _isPasswordVisible
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    color: colorScheme.onSurfaceVariant,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _isPasswordVisible = !_isPasswordVisible;
                                    });
                                  },
                                ),
                              ),
                              validator: _validatePassword,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Terms
                    const SizedBox(height: AppSpacing.gap8),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gap4),
                      // Text.rich (not RichText) so the line follows the
                      // system text size.
                      child: Text.rich(
                        TextSpan(
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          children: [
                            TextSpan(
                              text: context.l10n.signupTermsPrefix,
                            ),
                            TextSpan(
                              text: context.l10n.signupTermsOfService,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.primary,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: _termsRecognizer,
                            ),
                            TextSpan(text: context.l10n.signupTermsAnd),
                            TextSpan(
                              text: context.l10n.signupPrivacyPolicy,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.primary,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: _privacyRecognizer,
                            ),
                            TextSpan(text: context.l10n.signupTermsSuffix),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.gap32),

                    // Create Account Button
                    SizedBox(
                      height: 48,
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _submit,
                        child: _loading
                            ? SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  // token-exempt: button submitting
                                  strokeWidth: 2,
                                  color: colorScheme.onPrimary,
                                ),
                              )
                            : Text(
                                context.l10n.signupCreateAccount,
                                style: textTheme.titleSmall?.copyWith(
                                  color: colorScheme.onPrimary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.gap40),

              // Or continue with
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.gap24),
                child: Row(
                  children: [
                    Expanded(child: Divider(color: colorScheme.outlineVariant)),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gap16),
                      child: Text(
                        context.l10n.signupOrContinueWith,
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    Expanded(child: Divider(color: colorScheme.outlineVariant)),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.gap24),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Google Button
                  _SocialButton(
                    onTap: _handleGoogleSignIn,
                    label: context.l10n.signupSignInWithGoogle,
                    child: const FaIcon(FontAwesomeIcons.google, size: 20),
                  ),
                ],
              ),

              const SizedBox(height: AppSpacing.gap32),

              // Log in link
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    context.l10n.authSelectionHaveAccount,
                    style: textTheme.bodyMedium,
                  ),
                  Semantics(
                    key: const Key('loginLinkSemantics'),
                    button: true,
                    label: context.l10n.authSelectionLogIn,
                    excludeSemantics: true,
                    child: Tooltip(
                      message: context.l10n.authSelectionLogIn,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.rSmall),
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
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.gap4),
                            child: Text(
                              context.l10n.authSelectionLogIn,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap32),
            ],
          ),
        );
      },
    );
  }
}

class _SocialButton extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;
  final String label;

  const _SocialButton({
    required this.onTap,
    required this.child,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          child: Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }
}
