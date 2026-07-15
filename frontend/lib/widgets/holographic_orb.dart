// The holographic AI orb (Section 12). Three states:
//   idle      -> slow ambient "breathing" pulse
//   listening -> COMPLETELY STILL (per spec — stillness communicates "I'm listening")
//   speaking  -> reacts to audio amplitude, looks alive
import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum OrbState { idle, listening, speaking }

class HolographicOrb extends StatefulWidget {
  final OrbState state;
  /// 0.0–1.0 amplitude of current TTS audio, used only in [OrbState.speaking].
  final double amplitude;
  final double size;

  const HolographicOrb({
    super.key,
    required this.state,
    this.amplitude = 0.0,
    this.size = 220,
  });

  @override
  State<HolographicOrb> createState() => _HolographicOrbState();
}

class _HolographicOrbState extends State<HolographicOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<_Particle> _particles = [];
  final _rand = Random();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 6))
      ..repeat();
    for (int i = 0; i < 60; i++) {
      _particles.add(_Particle(
        angle: _rand.nextDouble() * 2 * pi,
        radiusFactor: 0.55 + _rand.nextDouble() * 0.45,
        speed: 0.15 + _rand.nextDouble() * 0.35,
        size: 1.5 + _rand.nextDouble() * 2.5,
      ));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        // Stillness is the whole point while listening — freeze the clock.
        final t = widget.state == OrbState.listening ? 0.0 : _controller.value;
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: _OrbPainter(
            t: t,
            state: widget.state,
            amplitude: widget.amplitude,
            particles: _particles,
          ),
        );
      },
    );
  }
}

class _Particle {
  final double angle;
  final double radiusFactor;
  final double speed;
  final double size;
  _Particle({required this.angle, required this.radiusFactor, required this.speed, required this.size});
}

class _OrbPainter extends CustomPainter {
  final double t;
  final OrbState state;
  final double amplitude;
  final List<_Particle> particles;

  _OrbPainter({required this.t, required this.state, required this.amplitude, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width / 2;

    // Breathing / speaking pulse factor
    double pulse;
    switch (state) {
      case OrbState.idle:
        pulse = 1.0 + sin(t * 2 * pi) * 0.04;
        break;
      case OrbState.listening:
        pulse = 1.0; // perfectly still
        break;
      case OrbState.speaking:
        pulse = 1.0 + amplitude * 0.18;
        break;
    }

    // Outer glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [AppColors.accent.withOpacity(0.45), AppColors.accent.withOpacity(0.0)],
      ).createShader(Rect.fromCircle(center: center, radius: baseRadius * pulse * 1.3))
      ..blendMode = BlendMode.plus;
    canvas.drawCircle(center, baseRadius * pulse * 1.3, glowPaint);

    // Core sphere
    final corePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withOpacity(0.9),
          AppColors.skyBlue.withOpacity(0.7),
          AppColors.midBlue.withOpacity(0.3),
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: baseRadius * pulse * 0.55));
    canvas.drawCircle(center, baseRadius * pulse * 0.55, corePaint);

    // Orbiting particles
    for (final p in particles) {
      final orbitAngle = p.angle + t * 2 * pi * p.speed * (state == OrbState.listening ? 0 : 1);
      final wobble = state == OrbState.speaking ? amplitude * 8 : 0;
      final r = baseRadius * p.radiusFactor * pulse + wobble;
      final dx = center.dx + cos(orbitAngle) * r;
      final dy = center.dy + sin(orbitAngle) * r;

      final particlePaint = Paint()
        ..color = AppColors.accent.withOpacity(0.75)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
      canvas.drawCircle(Offset(dx, dy), p.size, particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.state != state || oldDelegate.amplitude != amplitude;
}
