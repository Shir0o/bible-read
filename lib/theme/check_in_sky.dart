import 'package:flutter/material.dart';

/// Illustration palette for the check-in celebration page: the time-of-day sky
/// gradients, the sun, and the ink/cream chrome drawn over them. These are
/// hand-tuned artwork colours, not UI chrome, so they sit outside the
/// [ColorScheme] and are named here instead of inlined in the page.
class CheckInSky {
  CheckInSky._();

  // Sky gradients, top to bottom.
  static const List<Color> dawn = [
    Color(0xFFFFD3A6),
    Color(0xFFFFB4B8),
    Color(0xFFD9BDE8),
    Color(0xFFC3BCEE),
  ];
  static const List<Color> day = [
    Color(0xFFBFE6F7),
    Color(0xFFD8ECF6),
    Color(0xFFEFE6D8),
    Color(0xFFF6E9D4),
  ];
  static const List<Color> dusk = [
    Color(0xFFF9B98A),
    Color(0xFFE997AE),
    Color(0xFF9A7FCB),
    Color(0xFF6C5EA8),
  ];
  static const List<Color> night = [
    Color(0xFF241F3C),
    Color(0xFF332A55),
    Color(0xFF463A72),
    Color(0xFF5A4B8C),
  ];

  /// One day from midnight to midnight, left to right, in the skies above.
  static const List<Color> dayBand = [
    Color(0xFF332A55),
    Color(0xFF463A72),
    Color(0xFFFFB4B8),
    Color(0xFFFFD3A6),
    Color(0xFFD8ECF6),
    Color(0xFFBFE6F7),
    Color(0xFFF9B98A),
    Color(0xFFE997AE),
    Color(0xFF6C5EA8),
    Color(0xFF332A55),
    Color(0xFF241F3C),
  ];
  static const List<double> dayBandStops = [
    0,
    0.14,
    0.25,
    0.33,
    0.48,
    0.62,
    0.72,
    0.78,
    0.86,
    0.94,
    1,
  ];

  /// Behind the website's tear-off calendar, and its button.
  static const Color tearOff = Color(0xFF6A53AD);

  // The calendar itself: its paper and print, what is left of the page above
  // the tear, the edges of the pages underneath, and the shadows.
  static const Color paper = Color(0xFFFFFDFA);
  static const Color paperInk = Color(0xFF231E2C);
  static const Color paperInkSoft = Color(0xFF6C6577);
  static const Color paperStub = Color(0xFFF3EBDC);
  static const List<Color> paperEdges = [Color(0xFFE3D9C6), Color(0xFFCFC3AE)];
  static const Color padShadow = Color(0x591C1042);
  static const Color pageShadow = Color(0x4D1C1042);

  // Chrome drawn over the sky.
  static const Color ink = Color(0xFF2A2438);
  static const Color cream = Color(0xFFFFF3DE);
  static const Color nightSunBorder = Color(0xFF1A1630);
  static const Color buttonFill = Color(0xFFFFFDF8);
  static const Color warmNight = Color(0xFFFBD36B);

  // The flood of light behind the sun.
  static const List<Color> flood = [
    Color(0xFFFFF2C4),
    Color(0xFFFFD470),
    Color(0xFFF6A93C),
  ];

  // The dark-mode payoff glow: a muted amber-plum center fading into the
  // twilight/indigo night sky. Every stop keeps cream text above 6:1.
  static const List<Color> nightFlood = [
    Color(0xFF6B4560),
    Color(0xFF3F2E5E),
    Color(0xFF241F3C),
  ];

  // The sun disc.
  static const List<Color> sun = [Color(0xFFFFE9A8), Color(0xFFFFC24D)];
}
