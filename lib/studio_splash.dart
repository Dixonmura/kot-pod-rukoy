import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class StudioSplash extends StatefulWidget {
  const StudioSplash({super.key, this.onAnimationComplete});

  final VoidCallback? onAnimationComplete;

  static const artwork = 'assets/splash/kot-studio.png';
  static const duration = Duration(milliseconds: 840);
  static const stillDuration = Duration(milliseconds: 300);
  static const aspectRatio = 941 / 1672;

  @override
  State<StudioSplash> createState() => _StudioSplashState();
}

class _StudioSplashState extends State<StudioSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion =
      AnimationController(
        vsync: this,
        duration: StudioSplash.duration,
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finish();
      });

  Timer? _imageDeadline;
  bool _startScheduled = false;
  bool _finished = false;

  bool get _animate => widget.onAnimationComplete != null && !_finished;

  @override
  void initState() {
    super.initState();
    _watchForImage();
  }

  @override
  void didUpdateWidget(StudioSplash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.onAnimationComplete == null) !=
        (widget.onAnimationComplete == null)) {
      _watchForImage();
    }
  }

  void _watchForImage() {
    _imageDeadline?.cancel();
    if (_animate) {
      _imageDeadline = Timer(const Duration(milliseconds: 1800), _finish);
    } else if (_motion.isAnimating) {
      _motion.stop();
    }
  }

  void _afterPaint(VoidCallback action) {
    if (!_animate || _startScheduled || _motion.isAnimating) return;
    _startScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startScheduled = false;
      if (mounted && _animate) action();
    });
  }

  void _start({required bool reducedMotion}) {
    _imageDeadline?.cancel();
    if (reducedMotion) {
      _motion.animateTo(1, duration: StudioSplash.stillDuration);
    } else {
      _motion.forward(from: 0);
    }
  }

  void _finish() {
    if (!mounted || !_animate) return;
    _finished = true;
    _imageDeadline?.cancel();
    widget.onAnimationComplete?.call();
  }

  @override
  void dispose() {
    _imageDeadline?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: const Color(0xff02030b),
        child: Center(
          child: AspectRatio(
            aspectRatio: StudioSplash.aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  StudioSplash.artwork,
                  fit: BoxFit.fill,
                  semanticLabel: 'Кот под рукой · Dixon Studio',
                  frameBuilder: (context, child, frame, _) {
                    if (frame != null) {
                      _afterPaint(() => _start(reducedMotion: reducedMotion));
                    }
                    return child;
                  },
                  errorBuilder: (context, error, stack) {
                    _afterPaint(_finish);
                    return const SizedBox.expand();
                  },
                ),
                if (_animate && !reducedMotion)
                  CustomPaint(painter: _HorizonLight(_motion)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HorizonLight extends CustomPainter {
  _HorizonLight(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = progress.value;
    const begin = .09;
    const arrival = .64;
    final horizon = size.height * .6819;
    final beacon = Offset(size.width * .898, size.height * .6746);

    if (phase > begin && phase < arrival) {
      final time = (phase - begin) / (arrival - begin);
      final x = size.width * (.06 + .838 * Curves.easeIn.transform(time));
      final tail = math.max(0.0, x - size.width * .23);
      final lead = math.min(size.width, x + size.width * .022);
      final shimmer = Rect.fromLTRB(
        tail,
        horizon - size.height * .0036,
        lead,
        horizon + size.height * .0036,
      );
      canvas.drawRect(
        shimmer,
        Paint()
          ..blendMode = BlendMode.plus
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * .007)
          ..shader = const LinearGradient(
            stops: [0, .69, .90, 1],
            colors: [
              Color(0x007267fa),
              Color(0x416d5edb),
              Color(0xfbd9c6ff),
              Color(0x00ece5ff),
            ],
          ).createShader(shimmer),
      );
      final spark = Rect.fromCenter(
        center: Offset(x, horizon),
        width: size.width * .039,
        height: size.height * .013,
      );
      canvas.drawOval(
        spark,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = const RadialGradient(
            colors: [Color(0xeaf4f0ff), Color(0x00786bec)],
          ).createShader(spark),
      );
    }

    if (phase >= arrival && phase < .91) {
      final travel = (phase - arrival) / (.91 - arrival);
      final energy = math.sin(math.pi * math.pow(travel, .62).toDouble());
      final flare = Rect.fromCenter(
        center: beacon,
        width: size.width * .17,
        height: size.height * .17,
      );
      final warm = const Color(0xffffbb76).withValues(alpha: .78 * energy);
      canvas.drawOval(
        flare,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            stops: const [0, .19, 1],
            colors: [
              warm,
              warm.withValues(alpha: .34 * energy),
              Colors.transparent,
            ],
          ).createShader(flare),
      );
      final streak = Rect.fromLTWH(
        beacon.dx - size.width * .0013,
        beacon.dy - size.height * .095,
        size.width * .0026,
        size.height * .177,
      );
      canvas.drawRect(
        streak,
        Paint()
          ..blendMode = BlendMode.plus
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * .002)
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, warm, Colors.transparent],
          ).createShader(streak),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HorizonLight oldDelegate) =>
      oldDelegate.progress != progress;
}
