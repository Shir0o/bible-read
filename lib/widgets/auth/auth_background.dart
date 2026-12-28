import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class AuthBackground extends StatelessWidget {
  final WidgetBuilder builder;

  /// Dims the hero photograph so text and fields laid over it stay legible.
  /// For form pages whose content overlaps the hero band.
  final bool dimHero;

  /// False where the page lays out its own [AuthHero], sized to the space its
  /// content leaves. The photograph then also runs under the status bar.
  final bool showHero;

  const AuthBackground({
    super.key,
    required this.builder,
    this.dimHero = false,
    this.showHero = true,
  });

  /// Surface opacity laid over the photograph when [dimHero] is set.
  static const double dimHeroOpacity = 0.72;

  /// Height of the hero photograph band as a fraction of the screen height
  /// (design: auth.jsx AuthHero — `height: "57%"`).
  static const double heroBandHeightFraction = 0.57;

  @override
  Widget build(BuildContext context) {
    const colorScheme = AppTheme.designDarkScheme;

    return Theme(
      data: AppTheme.appTheme(colorScheme),
      child: Builder(
        builder: (context) {
          final colors = Theme.of(context).colorScheme;

          return Scaffold(
            backgroundColor: colors.surface,
            body: Stack(
              children: [
                if (showHero)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: MediaQuery.sizeOf(context).height *
                        AuthBackground.heroBandHeightFraction,
                    child: const AuthHero(),
                  ),
                if (dimHero)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: MediaQuery.sizeOf(context).height *
                        AuthBackground.heroBandHeightFraction,
                    child: ColoredBox(
                      color: colors.surface.withValues(
                        alpha: AuthBackground.dimHeroOpacity,
                      ),
                    ),
                  ),
                SafeArea(top: showHero, child: builder(context)),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The hero photograph, filling its box and fading into the page background.
class AuthHero extends StatelessWidget {
  const AuthHero({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          AppTheme.authHeroAssetPath,
          fit: BoxFit.cover,
          alignment: const Alignment(0, 0.24),
          errorBuilder: (context, error, stackTrace) =>
              ColoredBox(color: colors.surface),
        ),
        // Veil confined to the hero band (design: auth.jsx AuthHero).
        // It fades the photograph into the page background so there is
        // no hard edge where the image band ends.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                colors.surface.withValues(alpha: 0.22),
                colors.surface.withValues(alpha: 0.04),
                colors.surface.withValues(alpha: 0),
                colors.surface.withValues(alpha: 0.55),
                colors.surface,
              ],
              stops: const [0.0, 0.22, 0.62, 0.86, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}
