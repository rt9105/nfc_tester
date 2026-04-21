import 'package:flutter/material.dart';

class ScanAnimation extends StatefulWidget {
  final double size;
  const ScanAnimation({super.key, this.size = 100});

  @override
  State<ScanAnimation> createState() => _ScanAnimationState();
}

class _ScanAnimationState extends State<ScanAnimation>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _ripple1Controller;
  late final AnimationController _ripple2Controller;

  late final Animation<double> _pulseScale;
  late final Animation<double> _ripple1Scale;
  late final Animation<double> _ripple1Opacity;
  late final Animation<double> _ripple2Scale;
  late final Animation<double> _ripple2Opacity;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _ripple1Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _ripple2Controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _ripple2Controller.forward().then((_) {
      _ripple2Controller.repeat();
    });

    _pulseScale = Tween<double>(begin: 0.9, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _ripple1Scale = Tween<double>(begin: 1.0, end: 2.2).animate(
      CurvedAnimation(parent: _ripple1Controller, curve: Curves.easeOut),
    );
    _ripple1Opacity = Tween<double>(begin: 0.5, end: 0.0).animate(
      CurvedAnimation(parent: _ripple1Controller, curve: Curves.easeOut),
    );

    _ripple2Scale = Tween<double>(begin: 1.0, end: 2.2).animate(
      CurvedAnimation(parent: _ripple2Controller, curve: Curves.easeOut),
    );
    _ripple2Opacity = Tween<double>(begin: 0.5, end: 0.0).animate(
      CurvedAnimation(parent: _ripple2Controller, curve: Curves.easeOut),
    );

    // Offset ripple 2 by half the duration
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) _ripple2Controller.repeat();
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _ripple1Controller.dispose();
    _ripple2Controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final halfSize = widget.size / 2;

    return SizedBox(
      width: widget.size * 2.4,
      height: widget.size * 2.4,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Ripple 1
          AnimatedBuilder(
            animation: _ripple1Controller,
            builder: (_, _) => Transform.scale(
              scale: _ripple1Scale.value,
              child: Opacity(
                opacity: _ripple1Opacity.value,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
              ),
            ),
          ),
          // Ripple 2
          AnimatedBuilder(
            animation: _ripple2Controller,
            builder: (_, _) => Transform.scale(
              scale: _ripple2Scale.value,
              child: Opacity(
                opacity: _ripple2Opacity.value,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.primary.withValues(alpha: 0.25),
                  ),
                ),
              ),
            ),
          ),
          // Pulsing NFC icon circle
          AnimatedBuilder(
            animation: _pulseController,
            builder: (_, _) => Transform.scale(
              scale: _pulseScale.value,
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primaryContainer,
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.primary.withValues(alpha: 0.3),
                      blurRadius: 20,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Icon(
                  Icons.nfc,
                  size: halfSize,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
