import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// `SplashScreenView` (Views/SplashScreenView.swift): pulsing rings, red shield with an ECG
/// glyph, "MediRoutine" wordmark, taglines, spinner; finishes after 1.8 s.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // .easeInOut(duration: 1.2).repeatForever(autoreverses: true) (:24)
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);
  // logo spring 0.7 s (:79-81); text easeOut 0.8 s after 0.2 s (:82-84)
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..forward();
  Timer? _finish;

  @override
  void initState() {
    super.initState();
    _finish = Timer(
      const Duration(milliseconds: 1800),
      widget.onFinished,
    ); // :87-91
  }

  @override
  void dispose() {
    _finish?.cancel();
    _pulse.dispose();
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logoScale = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0, 0.7, curve: Curves.easeOutBack),
    );
    final textIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.2, 1, curve: Curves.easeOut),
    );
    final pulse = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);

    // Scaffold gives the text a Material ancestor (otherwise Flutter's debug fallback style shows)
    // and fills the screen like `.ignoresSafeArea()` (:11-12).
    return Scaffold(
      backgroundColor: const Color(0xFFFFF5F7), // :11
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            ScaleTransition(
              scale: Tween(begin: 0.6, end: 1.0).animate(logoScale),
              child: SizedBox(
                width: 200,
                height: 200,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ScaleTransition(
                      scale: Tween(begin: 0.95, end: 1.25).animate(pulse),
                      child: _circle(
                        160,
                        AppColors.primaryRed.withValues(alpha: 0.12),
                      ),
                    ),
                    _circle(125, AppColors.primaryRed.withValues(alpha: 0.2)),
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        gradient: AppColors.heroRedGradient,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primaryRed.withValues(alpha: 0.4),
                            blurRadius: 30,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: ScaleTransition(
                          scale: Tween(begin: 0.9, end: 1.1).animate(pulse),
                          child: const CustomPaint(
                            size: Size(48, 30),
                            painter: EcgGlyphPainter(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FadeTransition(
              opacity: textIn,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.15),
                  end: Offset.zero,
                ).animate(textIn),
                child: const Column(
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Medi',
                            style: TextStyle(color: Color(0xFF141923)),
                          ),
                          TextSpan(text: ' '),
                          TextSpan(
                            text: 'Routine',
                            style: TextStyle(color: AppColors.primaryRed),
                          ),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Your Health • Our Priority',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppColors.secondaryLight,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Healthy Today • Happier Tomorrow',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xD9EB2D4B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.only(bottom: 40),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.primaryRed,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circle(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

/// SF Symbol `waveform.path.ecg`: a flat line with one QRS spike.
class EcgGlyphPainter extends CustomPainter {
  const EcgGlyphPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, h * 0.55)
      ..lineTo(w * 0.28, h * 0.55)
      ..lineTo(w * 0.36, h * 0.35)
      ..lineTo(w * 0.44, h * 0.95)
      ..lineTo(w * 0.54, h * 0.05)
      ..lineTo(w * 0.62, h * 0.7)
      ..lineTo(w * 0.7, h * 0.55)
      ..lineTo(w, h * 0.55);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(EcgGlyphPainter old) => old.color != color;
}
