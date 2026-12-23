import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// خلفية داكنة مع توهج فيروزي وذهبي خفيف.
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.bgTop, AppColors.bg]),
          ),
        ),
      ),
      _glow(top: -120, right: -100, color: AppColors.teal, size: 320),
      _glow(bottom: -140, left: -120, color: AppColors.gold, size: 340, alpha: .10),
      Positioned.fill(child: child),
    ]);
  }

  Widget _glow({double? top, double? bottom, double? left, double? right, required Color color, required double size, double alpha = .16}) =>
      Positioned(
        top: top,
        bottom: bottom,
        left: left,
        right: right,
        child: IgnorePointer(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)]),
            ),
          ),
        ),
      );
}

/// بطاقة زجاجية شفافة.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? tint;
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.tint});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: (tint ?? Colors.white).withValues(alpha: tint == null ? .045 : .10),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: (tint ?? Colors.white).withValues(alpha: tint == null ? .09 : .30)),
        ),
        child: child,
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final IconData icon;
  const SectionTitle(this.text, this.icon, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 12),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.gold),
          const SizedBox(width: 8),
          Text(text, style: display(18)),
        ]),
      );
}

/// إطار الصورة على شكل مراية (قوس من فوق).
class MirrorFrame extends StatelessWidget {
  final double width, height;
  final Widget child;
  const MirrorFrame({super.key, required this.width, required this.height, required this.child});

  @override
  Widget build(BuildContext context) {
    final outer = BorderRadius.vertical(top: Radius.circular(width / 2), bottom: const Radius.circular(30));
    final inner = BorderRadius.vertical(top: Radius.circular(width / 2 - 6), bottom: const Radius.circular(24));
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: outer,
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [AppColors.gold.withValues(alpha: .85), AppColors.goldDeep.withValues(alpha: .35), AppColors.gold.withValues(alpha: .7)],
        ),
        boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: .14), blurRadius: 50, spreadRadius: 4)],
      ),
      child: ClipRRect(
        borderRadius: inner,
        child: ColoredBox(color: const Color(0xFF16232D), child: child),
      ),
    );
  }
}

/// خط مسح ضوئي بيتحرك فوق الصورة أثناء التحليل.
class ScanOverlay extends StatefulWidget {
  const ScanOverlay({super.key});
  @override
  State<ScanOverlay> createState() => _ScanOverlayState();
}

class _ScanOverlayState extends State<ScanOverlay> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_c.value);
          return Stack(children: [
            Positioned.fill(child: ColoredBox(color: AppColors.teal.withValues(alpha: .10))),
            Align(
              alignment: Alignment(0, -1 + 2 * t),
              child: Container(
                height: 70,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.teal.withValues(alpha: 0), AppColors.teal.withValues(alpha: .35), AppColors.teal.withValues(alpha: 0)],
                  ),
                ),
                alignment: Alignment.center,
                child: Container(height: 2, color: AppColors.teal, margin: const EdgeInsets.symmetric(horizontal: 8)),
              ),
            ),
          ]);
        },
      );
}

/// حلقة النتيجة: بتتعبى وبيعدّ الرقم من صفر.
class ScoreRing extends StatelessWidget {
  final int score;
  final Color color;
  final double size;
  const ScoreRing({super.key, required this.score, required this.color, this.size = 190});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: score / 100),
        duration: const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(v, color),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${(v * 100).round()}', style: display(size * .30, weight: FontWeight.w700, height: 1)),
                Text('من 100', style: TextStyle(color: AppColors.muted, fontSize: size * .075)),
              ]),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  _RingPainter(this.value, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, math.pi * 2, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = Colors.white.withValues(alpha: .07));
    if (value <= 0) return;
    final sweep = math.pi * 2 * value;
    canvas.drawArc(
      r,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [color.withValues(alpha: .55), color],
          stops: [0, value.clamp(0.01, 1)],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

/// زر رئيسي بتدرّج ذهبي.
class GoldButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;
  const GoldButton({super.key, required this.label, required this.icon, this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled || busy ? 1 : .45,
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(colors: [AppColors.gold, AppColors.goldDeep]),
          boxShadow: enabled ? [BoxShadow(color: AppColors.gold.withValues(alpha: .35), blurRadius: 24, offset: const Offset(0, 8))] : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: busy
                  ? const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFF1B1206)))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, color: const Color(0xFF1B1206)),
                      const SizedBox(width: 10),
                      Text(label, style: display(18, color: const Color(0xFF1B1206))),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}
