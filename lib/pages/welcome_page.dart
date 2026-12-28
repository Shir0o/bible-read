import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../widgets/auth/auth_background.dart';
import '../widgets/auth/web_landing.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../widgets/notice_at_collection.dart';

class WelcomePage extends StatelessWidget {
  final VoidCallback? onStartReading;
  final VoidCallback onGetStarted;
  final VoidCallback onLogin;

  const WelcomePage({
    super.key,
    this.onStartReading,
    required this.onGetStarted,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    // The website has its own front page. Its "Start reading" opens the
    // account screen, which also offers reading without an account.
    if (Breakpoints.web) {
      return WebLanding(onGetStarted: onGetStarted, onLogin: onLogin);
    }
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
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gap24, vertical: AppSpacing.gap40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Title
                      RichText(
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: textTheme.displaySmall?.copyWith(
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
                          children: [
                            TextSpan(text: context.l10n.welcomeTitleLine1),
                            TextSpan(
                              text: context.l10n.welcomeTitleLine2,
                              style: textTheme.displaySmall?.copyWith(
                                color: colorScheme.primary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap16),

                      // Description
                      Text(
                        context.l10n.welcomeDescription,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap24),

                      // Notice at Collection before guest sign-in
                      const NoticeAtCollection(),
                      const SizedBox(height: AppSpacing.gap24),

                      // Start Reading Button (primary)
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: onStartReading ?? onGetStarted,
                          child: Text(
                            context.l10n.welcomeStartReading,
                            style: textTheme.titleMedium?.copyWith(
                              color: colorScheme.onPrimary,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap12),

                      // I already have an account Button (secondary)
                      SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: onLogin,
                          child: Text(
                            context.l10n.welcomeHaveAccount,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap8),

                      // Create an account (smaller option)
                      Center(
                        child: TextButton(
                          onPressed: onGetStarted,
                          child: Text(
                            context.l10n.welcomeCreateAccount,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap16),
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
