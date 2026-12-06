import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vision_player/core/providers/app_providers.dart';
import 'package:vision_player/core/localization/app_strings.dart';
import 'package:vision_player/core/routing/app_router.dart';
import 'package:vision_player/core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.example.vision_player.audio',
    androidNotificationChannelName: 'VisionPlay audio playback',
    androidNotificationOngoing: true,
  );
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const VisionPlayApp(),
    ),
  );
}

class VisionPlayApp extends ConsumerWidget {
  const VisionPlayApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final language = ref.watch(appLanguageProvider);
    final backgroundPath = ref.watch(playerBackgroundImageProvider);
    final lightTheme = ref.watch(themeModeProvider);
    final palette = lightTheme ? AppPalette.light : AppPalette.dark;
    final themeMode = lightTheme ? ThemeMode.light : ThemeMode.dark;

    return _OpeningAppGate(
      themeMode: themeMode,
      app: MaterialApp.router(
        title: 'VisionPlay',
        debugShowCheckedModeBanner: false,
        locale: Locale(language == 'om' ? 'en' : language),
        supportedLocales: [
          for (final option in appLanguages)
            if (option.code != 'om') Locale(option.code),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          flutter_localizations.GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) {
          return Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: palette.background),
              if (backgroundPath != null && !kIsWeb)
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.24,
                    child: Image.file(
                      File(backgroundPath),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          ColoredBox(color: palette.background),
                    ),
                  ),
                ),
              child ?? const SizedBox.shrink(),
            ],
          );
        },
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        routerConfig: router,
      ),
    );
  }
}

class _OpeningAppGate extends StatefulWidget {
  const _OpeningAppGate({required this.app, required this.themeMode});

  final Widget app;
  final ThemeMode themeMode;

  @override
  State<_OpeningAppGate> createState() => _OpeningAppGateState();
}

class _OpeningAppGateState extends State<_OpeningAppGate> {
  bool _showOpening = true;

  void _showApp() {
    if (mounted) setState(() => _showOpening = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_showOpening) return widget.app;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: widget.themeMode,
      home: _OpeningSplash(onComplete: _showApp),
    );
  }
}

class _OpeningSplash extends StatefulWidget {
  const _OpeningSplash({required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<_OpeningSplash> createState() => _OpeningSplashState();
}

class _OpeningSplashState extends State<_OpeningSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoRotation;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _musicNoteBounce;
  late final Animation<double> _splashOpacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..addStatusListener(_handleAnimationStatus);
    _logoScale = Tween<double>(begin: 0.48, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.58, curve: Curves.easeOutBack),
      ),
    );
    _logoRotation = Tween<double>(begin: -0.18, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.58, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.18, 0.5, curve: Curves.easeOut),
    );
    _musicNoteBounce =
        TweenSequence<double>([
          TweenSequenceItem(
            tween: Tween<double>(
              begin: 0,
              end: -22,
            ).chain(CurveTween(curve: Curves.easeOut)),
            weight: 45,
          ),
          TweenSequenceItem(
            tween: Tween<double>(
              begin: -22,
              end: 0,
            ).chain(CurveTween(curve: Curves.bounceOut)),
            weight: 55,
          ),
        ]).animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.12, 0.82),
          ),
        );
    _splashOpacity = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.84, 1, curve: Curves.easeIn),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.forward();
    });
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      widget.onComplete();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_handleAnimationStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.isCompleted) return const SizedBox.shrink();
    final palette = context.palette;

    return AbsorbPointer(
      child: FadeTransition(
        opacity: _splashOpacity,
        child: ColoredBox(
          color: palette.background,
          child: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _controller,
                    child: Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        color: const Color(0xFF050A2E),
                        borderRadius: BorderRadius.circular(50),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.blue.withValues(alpha: 0.3),
                            blurRadius: 38,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(50),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/vido_launcher.png',
                              key: const ValueKey('opening-logo'),
                              fit: BoxFit.cover,
                            ),
                            const Positioned(
                              left: 94,
                              top: 143,
                              width: 25,
                              height: 23,
                              child: ColoredBox(color: Color(0xFF050A2E)),
                            ),
                            Positioned(
                              left: 94,
                              top: 143,
                              width: 22,
                              height: 25,
                              child: AnimatedBuilder(
                                animation: _controller,
                                builder: (context, child) =>
                                    Transform.translate(
                                      key: const ValueKey(
                                        'opening-music-note-motion',
                                      ),
                                      offset: Offset(0, _musicNoteBounce.value),
                                      child: child,
                                    ),
                                child: CustomPaint(
                                  key: const ValueKey('opening-music-note'),
                                  size: const Size(26, 28),
                                  painter: const _MusicNotePainter(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    builder: (context, child) => Transform.rotate(
                      angle: _logoRotation.value,
                      child: Transform.scale(
                        scale: _logoScale.value,
                        child: child,
                      ),
                    ),
                  ),
                  const SizedBox(height: 25),
                  FadeTransition(
                    opacity: _taglineOpacity,
                    child: Text(
                      'YOUR PERSONAL CINEMA',
                      style: TextStyle(
                        color: AppColors.blue,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MusicNotePainter extends CustomPainter {
  const _MusicNotePainter();

  static const _gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2EE6FF), Color(0xFF1A8CFF), Color(0xFF1747E8)],
    stops: [0, 0.55, 1],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = _gradient.createShader(const Rect.fromLTWH(0, 0, 120, 130));
    canvas.save();
    canvas.scale(size.width / 120, size.height / 130);

    canvas.save();
    canvas
      ..translate(30, 84)
      ..rotate(-22 * math.pi / 180)
      ..translate(-30, -84)
      ..drawOval(
        Rect.fromCenter(center: const Offset(30, 84), width: 44, height: 32),
        paint,
      );
    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(46, 20, 10, 62),
        const Radius.circular(4),
      ),
      paint,
    );
    final stem = Path()
      ..moveTo(56, 20)
      ..cubicTo(85, 24, 97, 44, 91, 70)
      ..cubicTo(87, 54, 75, 46, 56, 44)
      ..close();
    canvas
      ..drawPath(stem, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(covariant _MusicNotePainter oldDelegate) => false;
}
