import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Displays an error message when Firebase App Check fails to initialize.
class AppCheckErrorPage extends StatelessWidget {
  const AppCheckErrorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gap16),
          child: Text(
            context.l10n.appCheckErrorMessage,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
