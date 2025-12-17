import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:confetti/confetti.dart';
import 'package:incident_reporting_app/constants/route_names.dart';
import 'package:incident_reporting_app/services/navigation_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {  // Changed from SingleTickerProviderStateMixin
  late ConfettiController _confettiController;
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 2));
    
    // Initialize all animation controllers with proper vsync
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );
    
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _startAnimations();
    _navigateToOnboarding();
  }

  void _startAnimations() {
    Future.delayed(const Duration(milliseconds: 500), () {
      _scaleController.forward();
    });
    Future.delayed(const Duration(milliseconds: 1500), () {
      _confettiController.play();
      _pulseController.repeat(reverse: true);
    });
  }

  void _navigateToOnboarding() async {
    await Future.delayed(const Duration(seconds: 4));
    if (mounted) {
      NavigationService.navigateWithReplacement(RouteNames.onboarding);
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _scaleController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Enhanced Animated Background
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.5,
                colors: [
                  Colors.red[900]!.withOpacity(0.8),
                  Colors.black,
                ],
                stops: const [0.1, 0.9],
              ),
            ),
            child: CustomPaint(
              painter: _ParticlePainter(),
            ),
          ),

          // Animated Radar Waves
          Positioned.fill(
            child: CustomPaint(
              painter: _RadarWavePainter(animation: _pulseAnimation),
            ),
          ),

          // Main Content
          Center(
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Enhanced Animated Logo Container with Pulse
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulseAnimation.value,
                        child: child,
                      );
                    },
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.red[700]!,
                            Colors.red[900]!,
                          ],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red[700]!.withOpacity(0.5),
                            blurRadius: 30,
                            spreadRadius: 5,
                            offset: const Offset(0, 0),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Outer Ring with Rotation
                          Container(
                            width: 170,
                            height: 170,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                                width: 2,
                              ),
                            ),
                          ),
                          
                          // Inner Content
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Emergency Icon with Enhanced Animation
                              Icon(
                                Icons.security,
                                size: 70,
                                color: Colors.white,
                              )
                                  .animate(onPlay: (controller) => controller.repeat())
                                  .shimmer(
                                    delay: 1000.ms,
                                    duration: 2000.ms,
                                    color: Colors.white.withOpacity(0.5),
                                  )
                                  .then()
                                  .animate(onPlay: (controller) => controller.repeat())
                                  .scaleXY(
                                    duration: 1500.ms,
                                    begin: 1.0,
                                    end: 1.1,
                                    curve: Curves.elasticOut,
                                  ),

                              const SizedBox(height: 8),

                              // Enhanced Pulse Dot with Glow
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.white.withOpacity(0.8),
                                      blurRadius: 10,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              )
                                  .animate(onPlay: (controller) => controller.repeat())
                                  .scaleXY(
                                    duration: 1000.ms,
                                    begin: 1.0,
                                    end: 1.5,
                                    curve: Curves.easeInOut,
                                  )
                                  .fade(
                                    duration: 1000.ms,
                                    begin: 1.0,
                                    end: 0.3,
                                  ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 50),

                  // Enhanced Animated Text with Multiple Effects
                  Column(
                    children: [
                      // Main Title with Enhanced Typewriter Effect
                      AnimatedTextKit(
                        animatedTexts: [
                          TypewriterAnimatedText(
                            'KHIVISION',
                            textStyle: const TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 3,
                              shadows: [
                                Shadow(
                                  blurRadius: 10,
                                  color: Colors.red,
                                  offset: Offset(0, 0),
                                ),
                                Shadow(
                                  blurRadius: 20,
                                  color: Colors.red,
                                  offset: Offset(0, 0),
                                ),
                              ],
                            ),
                            speed: const Duration(milliseconds: 100),
                            cursor: '|',
                          ),
                        ],
                        totalRepeatCount: 1,
                      ),

                      const SizedBox(height: 10),

                      // Enhanced Subtitle with Fade Effect
                      Text(
                        'EMERGENCY RESPONSE SYSTEM',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white.withOpacity(0.9),
                          fontWeight: FontWeight.w300,
                          letterSpacing: 3,
                          shadows: [
                            Shadow(
                              blurRadius: 5,
                              color: Colors.red.withOpacity(0.5),
                              offset: const Offset(0, 0),
                            ),
                          ],
                        ),
                      )
                          .animate()
                          .fadeIn(delay: 1500.ms, duration: 1000.ms)
                          .slideY(begin: 0.3, end: 0, duration: 1000.ms),
                    ],
                  ),

                  const SizedBox(height: 60),

                  // Enhanced Animated Loading with Text
                  Column(
                    children: [
                      // Enhanced Rotating Loading with Gradient
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              Colors.red[700]!,
                              Colors.red[900]!,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.red.withOpacity(0.3),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Container(
                          margin: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.2),
                              width: 1,
                            ),
                          ),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.red[700]!),
                          ),
                        ),
                      )
                          .animate(onPlay: (controller) => controller.repeat())
                          .rotate(duration: 1500.ms),

                      const SizedBox(height: 20),

                      // Enhanced Loading Dots with Wave Animation
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (int index = 0; index < 3; index++)
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: Colors.red[700],
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.red.withOpacity(0.5),
                                    blurRadius: 5,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            )
                                .animate(onPlay: (controller) => controller.repeat())
                                .scaleXY(
                                  delay: (index * 200).ms,
                                  duration: 600.ms,
                                  begin: 1.0,
                                  end: 1.5,
                                  curve: Curves.easeInOut,
                                )
                                .fade(
                                  delay: (index * 200).ms,
                                  duration: 600.ms,
                                  begin: 1.0,
                                  end: 0.3,
                                ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      // Enhanced Loading Text
                      Text(
                        'Initializing Incident Detection Systems...',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 12,
                          fontWeight: FontWeight.w300,
                          shadows: [
                            Shadow(
                              blurRadius: 3,
                              color: Colors.red.withOpacity(0.3),
                              offset: const Offset(0, 0),
                            ),
                          ],
                        ),
                      )
                          .animate()
                          .fadeIn(delay: 1500.ms, duration: 1000.ms)
                          .slideY(
                            begin: 0.3,
                            end: 0,
                            duration: 1000.ms,
                            curve: Curves.easeOut,
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Enhanced Confetti Effect
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              colors: const [
                Colors.red,
                Colors.white,
                Colors.orange,
                Colors.yellow,
              ],
              createParticlePath: (size) {
                final path = Path();
                path.moveTo(0, 0);
                path.lineTo(size.width, 0);
                path.lineTo(size.width / 2, size.height);
                path.close();
                return path;
              },
            ),
          ),

          // Enhanced Bottom Copyright
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Text(
                  'Powered by Advanced AI Technology',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.6),
                    fontSize: 12,
                    fontWeight: FontWeight.w300,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '© 2025 KHIVISION Security Systems',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.4),
                    fontSize: 10,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Fixed Custom Particle Painter for background
class _ParticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.1)
      ..style = PaintingStyle.fill;

    final random = Random();

    // Draw random particles
    for (int i = 0; i < 50; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final radius = 1 + random.nextInt(3).toDouble();

      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// New Radar Wave Painter for enhanced background effect
class _RadarWavePainter extends CustomPainter {
  final Animation<double> animation;

  _RadarWavePainter({required this.animation});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = min(size.width, size.height) * 0.8;
    final currentRadius = maxRadius * animation.value;

    final paint = Paint()
      ..color = Colors.red.withOpacity(0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Draw multiple concentric circles
    for (int i = 0; i < 3; i++) {
      final radius = currentRadius - (i * 40);
      if (radius > 0) {
        canvas.drawCircle(center, radius, paint);
      }
    }

    // Draw radar sweep
    final sweepPaint = Paint()
      ..color = Colors.red.withOpacity(0.3)
      ..style = PaintingStyle.fill;

    final sweepAngle = 2 * pi * animation.value;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: maxRadius),
      -pi / 2,
      sweepAngle,
      true,
      sweepPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}