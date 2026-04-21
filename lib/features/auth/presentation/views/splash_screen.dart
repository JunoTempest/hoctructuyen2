// lib/features/auth/presentation/views/splash_screen.dart
import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double>   _fade;
  late Animation<double>   _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _scale = Tween<double>(begin: 0.7, end: 1.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut));
    _ctrl.forward();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.primary,
    body: Center(
      child: FadeTransition(
        opacity: _fade,
        child: ScaleTransition(
          scale: _scale,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 100, height: 100,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(Icons.school_rounded,
                  size: 60, color: Colors.white),
            ),
            const SizedBox(height: 20),
            const Text('EduApp',
                style: TextStyle(color: Colors.white, fontSize: 34,
                    fontWeight: FontWeight.w900, letterSpacing: 1.5)),
            const SizedBox(height: 6),
            const Text('Học trực tuyến mọi lúc mọi nơi',
                style: TextStyle(color: Colors.white70, fontSize: 14)),
            const SizedBox(height: 48),
            const SizedBox(width: 24, height: 24,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white54)),
          ]),
        ),
      ),
    ),
  );
}
