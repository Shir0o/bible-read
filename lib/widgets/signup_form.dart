import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';
import 'dart:async';
import '../services/error_logger.dart';
import 'animated_action_button.dart';
import 'success_animation.dart';
import '../services/private_user_data_service.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';

/// Form widget used to sign up a new user with email and password.
class SignupForm extends StatefulWidget {
  /// Auth instance used to create the account.
  final FirebaseAuth auth;

  /// Firestore instance used to store the user document.
  final FirebaseFirestore firestore;

  /// Optional callback invoked when the sign up completes successfully.
  final VoidCallback? onComplete;

  /// Service used for celebratory haptic feedback.
  final VibrationService vibrationService;

  /// Creates a [SignupForm].
  const SignupForm({
    super.key,
    required this.auth,
    required this.firestore,
    this.onComplete,
    VibrationService? vibrationService,
  }) : vibrationService = vibrationService ?? const VibrationService();

  @override
  State<SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends State<SignupForm> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _loading = false;

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  Future<void> _handleSignupError(Object error, StackTrace stackTrace) async {
    await ErrorLogger.log(error, stackTrace);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.signupFormFailed)),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    if (email.isEmpty || password.isEmpty || confirm.isEmpty) return;
    if (password != confirm) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(content: Text(context.l10n.signupFormPasswordsMismatch)),
      );
      return;
    }
    setState(() {
      _loading = true;
    });
    try {
      final credential = await widget.auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        await _handleSignupError(
          FirebaseAuthException(
            code: 'missing-user',
            message: 'Auth returned a null user after sign up.',
          ),
          StackTrace.current,
        );
        return;
      }
      await widget.firestore.collection('users').doc(user.uid).set({
        'name': user.displayName ?? '',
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
        widget.onComplete?.call();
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

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('signupEmailField'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            decoration:
                InputDecoration(labelText: context.l10n.accountEmailLabel),
          ),
          const SizedBox(height: AppSpacing.gap16),
          TextField(
            key: const Key('signupPasswordField'),
            controller: _passwordController,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: context.l10n.accountPasswordLabel,
              suffixIcon: IconButton(
                tooltip: _isPasswordVisible
                    ? context.l10n.accountHidePassword
                    : context.l10n.accountShowPassword,
                icon: Icon(
                  _isPasswordVisible ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () {
                  setState(() {
                    _isPasswordVisible = !_isPasswordVisible;
                  });
                },
              ),
            ),
            obscureText: !_isPasswordVisible,
          ),
          const SizedBox(height: AppSpacing.gap16),
          TextField(
            key: const Key('signupConfirmField'),
            controller: _confirmController,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: context.l10n.signupFormConfirmPassword,
              suffixIcon: IconButton(
                tooltip: _isConfirmPasswordVisible
                    ? context.l10n.accountHidePassword
                    : context.l10n.accountShowPassword,
                icon: Icon(
                  _isConfirmPasswordVisible
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
                onPressed: () {
                  setState(() {
                    _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                  });
                },
              ),
            ),
            obscureText: !_isConfirmPasswordVisible,
          ),
          const SizedBox(height: AppSpacing.gap8),
          AnimatedActionButton(
            onPressed: _submit,
            isLoading: _loading,
            vibrationService: widget.vibrationService,
            child: Text(context.l10n.signupFormSignUp),
          ),
        ],
      ),
    );
  }
}
