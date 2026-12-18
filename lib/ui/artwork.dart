import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';

IconData motifIcon(String motif) => switch (motif) {
      'ledger' => Icons.receipt_long,
      'repeat' => Icons.autorenew,
      'vault' => Icons.inventory_2,
      'boxes' => Icons.local_shipping,
      'hammer' => Icons.handyman,
      'shield' => Icons.verified_user,
      'calendar' => Icons.calendar_month,
      'paw' => Icons.pets,
      'gift' => Icons.card_giftcard,
      'rings' => Icons.favorite,
      'school' => Icons.school,
      'home' => Icons.home_work,
      _ => Icons.auto_stories,
    };

/// A poster drawn by code: two arcs, a scatter of dots and the app's own mark.
/// It moves only in transform and opacity, and it stops when the app is in the
/// background, so the first screen feels alive without costing frames.
class HeroArt extends StatefulWidget {
  const HeroArt({
    super.key,
    required this.motif,
    this.height = 180,
    this.caption,
  });

  final String motif;
  final double height;
  final String? caption;

  @override
  State<HeroArt> createState() => _HeroArtState();
}

class _HeroArtState extends State<HeroArt> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spec = AppScope.of(context).spec;
    final p = Palette.of(spec, theme.brightness);
    final icon = motifIcon(widget.motif);

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.primarySoft, p.accentSoft],
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value;
                return CustomPaint(
                  painter: _ArcPainter(
                    primary: p.primary,
                    accent: p.accent,
                    phase: t,
                  ),
                );
              },
            ),
            Center(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final bob = math.sin(_controller.value * math.pi * 2) * 4;
                  return Transform.translate(offset: Offset(0, bob), child: child);
                },
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: p.card,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.line),
                  ),
                  child: Icon(icon, size: 40, color: p.primary),
                ),
              ),
            ),
            if (widget.caption != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: Text(
                  widget.caption!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: p.ink),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.primary,
    required this.accent,
    required this.phase,
  });

  final Color primary;
  final Color accent;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = primary.withValues(alpha: 0.35);

    final center = Offset(size.width * 0.78, size.height * 0.22);
    for (var i = 1; i <= 3; i++) {
      final radius = size.height * (0.18 * i) + math.sin(phase * math.pi * 2) * 3;
      canvas.drawCircle(center, radius, paint);
    }

    final dot = Paint()..color = accent.withValues(alpha: 0.45);
    for (var i = 0; i < 7; i++) {
      final angle = phase * math.pi * 2 + i * (math.pi / 3.5);
      final r = size.height * 0.32 + (i % 3) * 9;
      final offset = Offset(
        size.width * 0.22 + math.cos(angle) * r,
        size.height * 0.66 + math.sin(angle) * r * 0.55,
      );
      canvas.drawCircle(offset, 2.6 + (i % 2), dot);
    }
  }

  @override
  bool shouldRepaint(covariant _ArcPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.primary != primary ||
      oldDelegate.accent != accent;
}
