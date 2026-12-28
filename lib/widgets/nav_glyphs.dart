// The navigation glyphs — a small family of stroke icons drawn for this app,
// replacing the Material outline/filled pairs on the bottom bar and rail.
//
// Every glyph is painted on the same 24×24 grid with the same 1.8 stroke
// weight, round caps and joins, so the three read as one family. Colours are
// resolved by the caller from the app theme; nothing here hardcodes palette
// values.
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared drawing constants: the logical grid the paths are authored on and
/// the stroke weight every glyph in the family uses.
const double _glyphGrid = 24;
const double _glyphStrokeWidth = 1.8;

/// Base painter: scales the 24-grid geometry to the laid-out size and applies
/// the shared stroke style.
abstract class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.color);

  final Color color;

  void draw(Canvas canvas, Paint stroke, Paint fill);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _glyphGrid, size.height / _glyphGrid);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _glyphStrokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    draw(canvas, stroke, fill);
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) => oldDelegate.color != color;
}

/// A glyph widget renders itself into a [size]-squared box.
mixin _GlyphWidget on StatelessWidget {
  Color get color;
  double get size;
  CustomPainter get painter;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: painter);
}

/// Today — a sun. The reader's daily reading.
class TodayGlyph extends StatelessWidget with _GlyphWidget {
  const TodayGlyph({super.key, required this.color, this.size = 24});

  @override
  final Color color;

  @override
  final double size;

  @override
  CustomPainter get painter => _TodayPainter(color);
}

class _TodayPainter extends _GlyphPainter {
  _TodayPainter(super.color);

  @override
  void draw(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawCircle(const Offset(12, 12), 4.2, stroke);
    final rays = Path();
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final sin = math.sin(angle);
      final cos = math.cos(angle);
      rays.moveTo(12 + 7.2 * cos, 12 + 7.2 * sin);
      rays.lineTo(12 + 9.6 * cos, 12 + 9.6 * sin);
    }
    canvas.drawPath(rays, stroke);
  }
}

/// Circle — a ring of three readers. Everyone you share a Group with.
class CircleGlyph extends StatelessWidget with _GlyphWidget {
  const CircleGlyph({super.key, required this.color, this.size = 24});

  @override
  final Color color;

  @override
  final double size;

  @override
  CustomPainter get painter => _CirclePainter(color);
}

class _CirclePainter extends _GlyphPainter {
  _CirclePainter(super.color);

  @override
  void draw(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawCircle(const Offset(12, 12), 7.6, stroke);
    // Three beads seated on the ring at 90°, 210° and 330°.
    canvas.drawCircle(const Offset(12, 4.4), 2.1, fill);
    canvas.drawCircle(const Offset(5.42, 15.8), 2.1, fill);
    canvas.drawCircle(const Offset(18.58, 15.8), 2.1, fill);
  }
}

/// Path — a route from a start point to a destination ring.
class PathGlyph extends StatelessWidget with _GlyphWidget {
  const PathGlyph({super.key, required this.color, this.size = 24});

  @override
  final Color color;

  @override
  final double size;

  @override
  CustomPainter get painter => _PathPainter(color);
}

class _PathPainter extends _GlyphPainter {
  _PathPainter(super.color);

  @override
  void draw(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawCircle(const Offset(5.6, 18.4), 2.0, fill);
    canvas.drawPath(
      Path()
        ..moveTo(7.6, 18.4)
        ..cubicTo(13.6, 18.4, 10.4, 5.6, 16.2, 5.6),
      stroke,
    );
    canvas.drawCircle(const Offset(18.4, 5.6), 2.2, stroke);
  }
}

/// The app's mark — an open book. Shown in the top bar and on the rail.
class BookGlyph extends StatelessWidget with _GlyphWidget {
  const BookGlyph({super.key, required this.color, this.size = 26});

  @override
  final Color color;

  @override
  final double size;

  @override
  CustomPainter get painter => _BookPainter(color);
}

class _BookPainter extends _GlyphPainter {
  _BookPainter(super.color);

  @override
  void draw(Canvas canvas, Paint stroke, Paint fill) {
    const corner = Radius.circular(1.6); // token-exempt: glyph artwork
    canvas.drawPath(
      Path()
        // The two pages and the spine.
        ..moveTo(12, 6.6)
        ..cubicTo(10.4, 4.8, 8.2, 4, 5.8, 4)
        ..lineTo(5.8, 15.6)
        ..cubicTo(8.4, 15.6, 10.6, 16.6, 12, 18)
        ..cubicTo(13.4, 16.6, 15.6, 15.6, 18.2, 15.6)
        ..lineTo(18.2, 4)
        ..cubicTo(15.8, 4, 13.6, 4.8, 12, 6.6)
        ..close()
        ..moveTo(12, 6.6)
        ..lineTo(12, 18)
        // The cover showing behind them.
        ..moveTo(5.8, 7)
        ..lineTo(4.6, 7)
        ..arcToPoint(const Offset(3, 8.6), radius: corner, clockwise: false)
        ..lineTo(3, 17.6)
        ..arcToPoint(const Offset(4.6, 19.2), radius: corner, clockwise: false)
        ..cubicTo(8, 19, 10, 19.4, 12, 20.4)
        ..cubicTo(14, 19.4, 16, 19, 19.4, 19.2)
        ..arcToPoint(const Offset(21, 17.6), radius: corner, clockwise: false)
        ..lineTo(21, 8.6)
        ..arcToPoint(const Offset(19.4, 7), radius: corner, clockwise: false)
        ..lineTo(18.2, 7),
      stroke,
    );
  }
}
