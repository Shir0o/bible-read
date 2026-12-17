import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import '../services/error_logger.dart';
import 'animated_action_button.dart';
import '../theme/app_theme.dart';

/// Simple email/password sign-in form.
class LoginForm extends StatefulWidget {
  /// Auth instance used to sign in.
  final FirebaseAuth auth;

  /// Optional callback invoked when sign in completes successfully.
  final VoidCallback? onComplete;

  /// Creates a [LoginForm].
  const LoginForm({super.key, required this.auth, this.onComplete});

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _loading = false;
  bool _isPasswordVisible = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) return;
    setState(() {
      _loading = true;
    });
    try {
      await widget.auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (mounted) {
        widget.onComplete?.call();
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('Failed to sign in: $e');
      }
      ErrorLogger.log(e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.loginFormFailed),
          ),
        );
      }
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
            key: const Key('loginEmailField'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            decoration:
                InputDecoration(labelText: context.l10n.accountEmailLabel),
          ),
          const SizedBox(height: AppSpacing.gap16),
          TextField(
            key: const Key('loginPasswordField'),
            controller: _passwordController,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) => _submit(),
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
          AnimatedActionButton(
            onPressed: _submit,
            isLoading: _loading,
            child: Text(context.l10n.loginFormSignIn),
          ),
        ],
      ),
    );
  }
}
