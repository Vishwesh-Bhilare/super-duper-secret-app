import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Layered green hills + sun used as the header art.
class HillsPainter extends CustomPainter {
  const HillsPainter({this.tall = false});
  final bool tall;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (!tall) {
      // Header sun (the tall home variant draws its own sun up by the title).
      final sun = Paint()..color = BirdVoiceColors.gold;
      canvas.drawCircle(Offset(w * 0.8, h * 0.33), 34, sun);
    }

    // The tall (home) variant fills the screen, so its hill crests start
    // higher up, matching the mock-up's layered waves.
    final back = tall
        ? (Path()
            ..moveTo(0, h * 0.46)
            ..quadraticBezierTo(w * 0.18, h * 0.33, w * 0.38, h * 0.47)
            ..quadraticBezierTo(w * 0.58, h * 0.59, w * 0.72, h * 0.45)
            ..quadraticBezierTo(w * 0.86, h * 0.36, w, h * 0.39)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close())
        : (Path()
            ..moveTo(0, h * 0.74)
            ..quadraticBezierTo(w * 0.15, h * 0.5, w * 0.33, h * 0.67)
            ..quadraticBezierTo(w * 0.55, h * 0.8, w * 0.7, h * 0.63)
            ..quadraticBezierTo(w * 0.85, h * 0.55, w, h * 0.55)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close());
    canvas.drawPath(back, Paint()..color = BirdVoiceColors.forestMid);

    final front = tall
        ? (Path()
            ..moveTo(0, h * 0.68)
            ..quadraticBezierTo(w * 0.22, h * 0.55, w * 0.46, h * 0.7)
            ..quadraticBezierTo(w * 0.72, h * 0.83, w, h * 0.63)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close())
        : (Path()
            ..moveTo(0, h * 0.88)
            ..quadraticBezierTo(w * 0.2, h * 0.68, w * 0.44, h * 0.84)
            ..quadraticBezierTo(w * 0.7, h * 0.95, w, h * 0.76)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close());
    canvas.drawPath(front, Paint()..color = BirdVoiceColors.forestLight);

    // Small birds in the sky.
    final wing = Paint()
      ..color = BirdVoiceColors.cream
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    void bird(double x, double y, double s) {
      final p = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + s * 0.5, y - s * 0.6, x + s, y)
        ..quadraticBezierTo(x + s * 1.5, y - s * 0.6, x + s * 2, y);
      canvas.drawPath(p, wing);
    }

    bird(w * 0.50, h * (tall ? 0.28 : 0.4), 11);
    bird(w * 0.58, h * (tall ? 0.24 : 0.3), 8);
  }

  @override
  bool shouldRepaint(covariant HillsPainter old) => old.tall != tall;
}

/// Bird photo from assets. Falls back to a soft placeholder if the file is missing.
class BirdPhoto extends StatelessWidget {
  const BirdPhoto({
    super.key,
    required this.asset,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });
  final String? asset;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFDFE6C8), Color(0xFFB9CDA6)],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.flutter_dash,
          size: 40,
          color: BirdVoiceColors.forestLight,
        ),
      ),
    );
    if (asset == null) return fallback;
    return Image.asset(
      asset!,
      fit: fit,
      alignment: alignment,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

/// "85% match" pill.
class ScoreBadge extends StatelessWidget {
  const ScoreBadge({super.key, required this.percent});
  final int percent;

  @override
  Widget build(BuildContext context) {
    final strong = percent >= 75;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: strong ? BirdVoiceColors.goodBg : BirdVoiceColors.warnBg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        '$percent% match',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: strong ? BirdVoiceColors.goodFg : BirdVoiceColors.warnFg,
        ),
      ),
    );
  }
}

/// Tappable "▸ 2:15–2:18" button.
class ClipChip extends StatelessWidget {
  const ClipChip({
    super.key,
    required this.clip,
    required this.onTap,
    this.onDark = false,
    this.expand = false,
  });
  final ClipRange clip;
  final VoidCallback? onTap;
  final bool onDark;

  /// Fill the available width (used for the two-column chip grid).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onDark ? const Color(0xFFFFF8E6) : BirdVoiceColors.chip,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: onDark
            ? BorderSide.none
            : const BorderSide(color: BirdVoiceColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: 44,
            minWidth: expand ? double.infinity : 120,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 12),
              const Icon(
                Icons.play_arrow_rounded,
                size: 20,
                color: BirdVoiceColors.forest,
              ),
              const SizedBox(width: 4),
              Text(
                clip.label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: BirdVoiceColors.forest,
                ),
              ),
              const SizedBox(width: 14),
            ],
          ),
        ),
      ),
    );
  }
}

/// Leafy branch in a corner, as in the mock-up artwork.
class LeafBranch extends StatelessWidget {
  const LeafBranch({super.key, required this.width, this.flip = false});
  final double width;
  final bool flip;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scaleX: flip ? -1 : 1,
    child: CustomPaint(
      size: Size(width, width * 0.55),
      painter: _LeafPainter(),
    ),
  );
}

class _LeafPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Stem arcs gently across the top; leaves droop below it.
    Offset stemPoint(double t) {
      final x = w * t;
      final y = h * (0.06 + 0.34 * t - 0.26 * t * t);
      return Offset(x, y);
    }

    final stem = Path()..moveTo(-4, stemPoint(0).dy);
    for (var i = 1; i <= 20; i++) {
      stem.lineTo(stemPoint(i / 20).dx, stemPoint(i / 20).dy);
    }
    canvas.drawPath(
      stem,
      Paint()
        ..color = BirdVoiceColors.leaf
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    final leaf = Paint()..color = BirdVoiceColors.leaf;
    // (position along stem, length, angle below horizontal)
    final leaves = <(double, double, double)>[
      (0.14, 34, 1.15),
      (0.30, 42, 1.0),
      (0.47, 40, 0.9),
      (0.64, 36, 0.75),
      (0.80, 30, 0.55),
      (0.94, 26, 0.35),
    ];
    for (final (t, len, angle) in leaves) {
      final p = stemPoint(t);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle);
      canvas.drawOval(Rect.fromLTWH(0, -len * 0.20, len, len * 0.40), leaf);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _LeafPainter old) => false;
}

/// Dark grass silhouettes along the bottom corners of the home screen.
class GrassSilhouette extends StatelessWidget {
  const GrassSilhouette({
    super.key,
    required this.width,
    required this.height,
    this.flip = false,
  });
  final double width;
  final double height;
  final bool flip;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scaleX: flip ? -1 : 1,
    child: CustomPaint(size: Size(width, height), painter: _GrassPainter()),
  );
}

class _GrassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint()..color = const Color(0xFF0A2A1C);
    // Blade control points: (base x, tip height fraction, lean)
    final blades = <(double, double, double)>[
      (0.04, 0.95, -0.14),
      (0.16, 0.74, 0.06),
      (0.28, 0.88, -0.05),
      (0.44, 0.62, 0.18),
      (0.62, 0.50, -0.20),
      (0.80, 0.38, 0.12),
    ];
    for (final (bx, hf, lean) in blades) {
      final baseX = w * bx;
      final tipX = baseX + w * lean;
      final tipY = h * (1 - hf);
      final halfBase = w * 0.075;
      final path = Path()
        ..moveTo(baseX - halfBase, h)
        ..quadraticBezierTo(
          baseX + w * lean * 0.4 - halfBase * 0.35,
          h * (1 - hf * 0.55),
          tipX,
          tipY,
        )
        ..quadraticBezierTo(
          baseX + w * lean * 0.4 + halfBase * 0.55,
          h * (1 - hf * 0.5),
          baseX + halfBase,
          h,
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GrassPainter old) => false;
}

/// One lane per species showing when it was heard.
class SoundscapeTimeline extends StatelessWidget {
  const SoundscapeTimeline({
    super.key,
    required this.detections,
    required this.total,
  });
  final List<Detection> detections;
  final Duration total;

  @override
  Widget build(BuildContext context) {
    final lanes = detections.take(BirdVoiceColors.lanes.length).toList();
    return Semantics(
      label: 'Timeline showing when each detected bird was heard',
      child: SizedBox(
        height: lanes.length * 16.0,
        width: double.infinity,
        child: CustomPaint(painter: _TimelinePainter(lanes, total)),
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.lanes, this.total);
  final List<Detection> lanes;
  final Duration total;

  @override
  void paint(Canvas canvas, Size size) {
    final totalMs = total.inMilliseconds.clamp(1, 1 << 31).toDouble();
    final track = Paint()..color = const Color(0xFFECE7D6);
    for (var i = 0; i < lanes.length; i++) {
      final y = i * 16.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, y, size.width, 10),
          const Radius.circular(5),
        ),
        track,
      );
      final paint = Paint()..color = BirdVoiceColors.lanes[i];
      for (final c in lanes[i].clips) {
        final x = c.start.inMilliseconds / totalMs * size.width;
        final w = ((c.end - c.start).inMilliseconds / totalMs * size.width)
            .clamp(6.0, size.width);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, 10),
            const Radius.circular(3),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter old) =>
      old.lanes != lanes || old.total != total;
}
