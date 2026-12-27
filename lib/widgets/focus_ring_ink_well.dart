// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// An [InkWell] that also draws a clear ring while it has keyboard focus.
/// Needs a [Material] above it, like any [InkWell].
class FocusRingInkWell extends StatefulWidget {
  const FocusRingInkWell({
    super.key,
    required this.onTap,
    required this.borderRadius,
    required this.child,
  });

  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  State<FocusRingInkWell> createState() => _FocusRingInkWellState();
}

class _FocusRingInkWellState extends State<FocusRingInkWell> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          border: _focused
              ? Border.all(
                  color: Theme.of(context).colorScheme.primary,
                  width: 3,
                )
              : null,
        ),
        child: InkWell(
          onTap: widget.onTap,
          onFocusChange: (focused) => setState(() => _focused = focused),
          borderRadius: widget.borderRadius,
          child: widget.child,
        ),
      );
}
