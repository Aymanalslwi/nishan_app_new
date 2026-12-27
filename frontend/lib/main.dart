import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'services/api_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/locale_provider.dart';
import 'screens/welcome_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'utils/app_theme.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_translations.dart';
import 'services/storage_service.dart';
import 'providers/streak_provider.dart';
import 'services/local_notification_service.dart';
import 'services/fcm_service.dart';
import 'utils/ad_helper.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'utils/constants.dart';
import 'services/runtime_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await RuntimeConfig.init();
  try {
    final packageInfo = await PackageInfo.fromPlatform();
    AppConstants.appVersion = packageInfo.version;
  } catch (_) {}
  
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }
  unawaited(AdHelper.syncAndInitialize());
  unawaited(LocalNotificationService.initialize().catchError((_) {}));
  unawaited(FCMService.initialize().catchError((_) {}));
  runApp(const NishanApp());
}

class NishanApp extends StatefulWidget {
  const NishanApp({super.key});

  @override
  State<NishanApp> createState() => _NishanAppState();
}

class _NishanAppState extends State<NishanApp> {
  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => StreakProvider()),
      ],
      child: const AppInitializer(),
    );
  }
}

class AppInitializer extends StatefulWidget {
  const AppInitializer({super.key});

  @override
  State<AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends State<AppInitializer> {
  bool _hasInternet = true;
  bool _isMaintenance = false;
  bool _isForceUpdate = false;
  bool _hasOptionalUpdate = false;
  bool _skippedUpdate = false;
  String _playStoreUrl = 'https://play.google.com/store/apps/details?id=com.nishan.official';
  bool _isChecking = false;
  Timer? _timer;

  int _pollTick = 0;

  @override
  void initState() {
    super.initState();
    _checkInternetConnection();
    // Fast 5s recovery while offline/maintenance; light 45s poll when healthy
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      _pollTick++;
      if (!_hasInternet || _isMaintenance || _pollTick % 9 == 0) {
        _checkInternetConnection();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final streakProvider = Provider.of<StreakProvider>(context, listen: false);
      authProvider.init();
      streakProvider.init();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool _isVersionNewer(String server, String current) {
    List<int> parse(String v) => v
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .toList();
    final s = parse(server);
    final c = parse(current);
    final len = s.length > c.length ? s.length : c.length;
    for (var i = 0; i < len; i++) {
      final a = i < s.length ? s[i] : 0;
      final b = i < c.length ? c[i] : 0;
      if (a != b) return a > b;
    }
    return false;
  }

  Future<void> _checkInternetConnection() async {
    if (_isChecking) return;
    setState(() {
      _isChecking = true;
    });
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 3));
      final connected = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      if (_hasInternet != connected) {
        setState(() {
          _hasInternet = connected;
        });
      }

      if (connected) {
        // Connected to internet: check maintenance status and app updates from backend API
        try {
          final response = await http.get(Uri.parse('${ApiService.baseUrl}/config'))
              .timeout(const Duration(seconds: 3));
          if (response.statusCode == 200) {
            final Map<String, dynamic> data = jsonDecode(response.body);
            if (data['status'] == 'success') {
              final status = data['app_status']?.toString();
              final serverVersion = data['app_version']?.toString() ?? '1.0.0';
              final force = data['force_update'] == true;
              final storeUrl = data['play_store_url']?.toString() ?? _playStoreUrl;

              setState(() {
                _isMaintenance = (status == 'maintenance');
                _playStoreUrl = storeUrl;
                
                final serverIsNewer = _isVersionNewer(serverVersion, AppConstants.appVersion);
                if (force && serverIsNewer) {
                  _isForceUpdate = true;
                  _hasOptionalUpdate = false;
                } else {
                  _isForceUpdate = false;
                  _hasOptionalUpdate = false;
                }
              });
            }
          }
        } catch (_) {
          // Keep state as is on connection error to server
        }
      }
    } catch (_) {
      if (_hasInternet != false) {
        setState(() {
          _hasInternet = false;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  Widget _buildMaintenanceScreen(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF010E24), // Premium dark mode background only
      body: Stack(
        children: [
          // Background Glows
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1E3A8A).withOpacity(0.3),
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -150,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF3B82F6).withOpacity(0.1),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(),
                  // Glowing Construction Icon
                  Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A8A).withOpacity(0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF3B82F6).withOpacity(0.25),
                        width: 1.5,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.construction_rounded,
                        size: 60,
                        color: Color(0xFF3B82F6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  // Title
                  const Text(
                    'التطبيق في وضع صيانة مؤقت',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.amberAccent,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  // Subtitle
                  const Text(
                    'التطبيق حالياً تحت الصيانة لتحسين أداء الخدمات وإضافة ميزات جديدة ومثيرة. سنعود للعمل قريباً جداً، شكراً لتفهمكم وصبركم.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      height: 1.6,
                      color: Colors.white70,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const Spacer(),
                  // Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        _checkInternetConnection();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: _isChecking
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              'تحديث الحالة',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpdateScreen(BuildContext context, {required bool isForce}) {
    return Scaffold(
      backgroundColor: const Color(0xFF010E24), // Premium dark mode background only
      body: Stack(
        children: [
          // Background Glows
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1E3A8A).withOpacity(0.3),
              ),
            ),
          ),
          Positioned(
            bottom: -150,
            left: -150,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF3B82F6).withOpacity(0.1),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(),
                  // Glowing Upgrade Icon
                  Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3A8A).withOpacity(0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF3B82F6).withOpacity(0.25),
                        width: 1.5,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.system_update_rounded,
                        size: 60,
                        color: Color(0xFF3B82F6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  // Title
                  Text(
                    isForce ? 'تحديث إجباري جديد' : 'يتوفر تحديث جديد للبرنامج',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.amberAccent,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  // Subtitle
                  Text(
                    isForce 
                      ? 'عذراً، يجب عليك تحديث التطبيق إلى النسخة الأخيرة للاستمرار في استخدامه والاستفادة من الخدمات المحدثة.'
                      : 'يسعدنا إعلامك بوجود تحديث جديد يضيف ميزات جديدة ويحسن الأداء العام للتطبيق. هل ترغب بالتحديث الآن؟',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      height: 1.6,
                      color: Colors.white70,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const Spacer(),
                  // Action Buttons
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse(_playStoreUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.download_rounded, color: Colors.white),
                      label: const Text(
                        'تحديث الآن',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                  if (!isForce) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            _skippedUpdate = true;
                          });
                        },
                        child: const Text(
                          'تخطي لاحقاً',
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 16,
                            color: Colors.white60,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoInternetScreen(BuildContext context, bool isDark) {
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF010E24) : Colors.white,
      body: Stack(
        children: [
          // Background Glows
          if (isDark) ...[
            Positioned(
              top: -100,
              right: -100,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF1E3A8A).withOpacity(0.3),
                ),
              ),
            ),
            Positioned(
              bottom: -150,
              left: -150,
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF3B82F6).withOpacity(0.1),
                ),
              ),
            ),
          ],
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(),
                  // Glowing Wifi Off Icon
                  Container(
                    width: 130,
                    height: 130,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E3A8A).withOpacity(0.1) : Colors.blue.shade50,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark ? const Color(0xFF3B82F6).withOpacity(0.25) : Colors.blue.shade200,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.wifi_off_rounded,
                        size: 60,
                        color: isDark ? const Color(0xFF3B82F6) : const Color(0xFF2563EB),
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  // Title
                  const Text(
                    'لا يوجد اتصال بالإنترنت',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  // Subtitle
                  Text(
                    'يبدو أنك غير متصل بالشبكة. يرجى التحقق من اتصال الواي فاي أو بيانات الهاتف لتتمكن من استخدام التطبيق.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      height: 1.6,
                      color: isDark ? Colors.white70 : Colors.black54,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const Spacer(),
                  // Action Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        _checkInternetConnection();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: _isChecking
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              'إعادة المحاولة',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ThemeProvider, LocaleProvider>(
      builder: (context, themeProvider, localeProvider, _) {
        final isDark = themeProvider.themeMode == ThemeMode.dark;
        return MaterialApp(
          title: 'Nishan',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeProvider.themeMode,
          locale: localeProvider.locale,
          supportedLocales: const [
            Locale('ar'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            AppTranslationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            if (!_hasInternet) {
              return _buildNoInternetScreen(context, isDark);
            }
            if (_isMaintenance) {
              return _buildMaintenanceScreen(context);
            }
            if (_isForceUpdate) {
              return _buildUpdateScreen(context, isForce: true);
            }
            if (_hasOptionalUpdate && !_skippedUpdate) {
              return _buildUpdateScreen(context, isForce: false);
            }
            return child!;
          },
          home: const SplashScreen(),
          routes: {
            '/welcome': (context) => const WelcomeScreen(),
            '/auth': (context) => const AuthScreen(),
            '/home': (context) => const HomeScreen(),
          },
        );
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _animationController;
  late AnimationController _glowController;
  
  late Animation<double> _targetRotation;
  late Animation<double> _targetLock;
  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;
  late Animation<double> _rippleProgress;
  late Animation<double> _particleBlast;
  late Animation<double> _textFade;
  late Animation<double> _textSlide;
  late Animation<double> _loaderFade;

  final List<SplashParticle> _particles = [];
  bool _particlesInitialized = false;

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    // 1. Target rotates rapidly from 0 to 1.5 * pi
    _targetRotation = Tween<double>(begin: 0.0, end: 1.5 * math.pi).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeOutCubic),
      ),
    );

    // 2. Target locks in (shrinks and fades)
    _targetLock = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    // 3. Logo scales up elastically once target starts locking
    _logoScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.3, 0.65, curve: Curves.elasticOut),
      ),
    );

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.3, 0.45, curve: Curves.easeIn),
      ),
    );

    // Ripple progress starting from logo pop
    _rippleProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.35, 0.75, curve: Curves.easeOut),
      ),
    );

    // 4. Particle blast begins when logo pops open
    _particleBlast = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.35, 0.85, curve: Curves.easeOutCubic),
      ),
    );

    // 5. Text fades and slides up
    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.55, 0.8, curve: Curves.easeOut),
      ),
    );

    _textSlide = Tween<double>(begin: 24.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.55, 0.8, curve: Curves.easeOutBack),
      ),
    );

    // 6. Loading indicator fades in at the very end
    _loaderFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.75, 1.0, curve: Curves.easeIn),
      ),
    );

    // Start animation
    _animationController.forward();

    // Check login when the animation is finished
    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _checkPersistentLogin();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  void _ensureParticlesInitialized(Color primaryColor) {
    if (_particlesInitialized) return;
    
    final icons = [
      Icons.sports_esports,
      Icons.emoji_events,
      Icons.flash_on,
      Icons.star_rounded,
      Icons.videogame_asset,
      Icons.monetization_on_outlined,
    ];
    final rand = math.Random();
    
    for (int i = 0; i < 18; i++) {
      _particles.add(SplashParticle(
        icon: icons[rand.nextInt(icons.length)],
        angle: rand.nextDouble() * 2 * math.pi,
        speed: 0.4 + rand.nextDouble() * 0.6,
        size: 12.0 + rand.nextDouble() * 10.0,
        color: primaryColor.withOpacity(0.4 + rand.nextDouble() * 0.5),
      ));
    }
    _particlesInitialized = true;
  }

  Future<void> _checkPersistentLogin() async {
    try {
      final String? token = await StorageService.getToken();

      if (token != null) {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.init();

        if (!mounted) return;
        Navigator.of(context).pushReplacementNamed('/home');
        return;
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/auth');
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/auth');
    }
  }

  Widget _buildParticles(double progress, Color primaryColor) {
    if (progress <= 0.0) return const SizedBox();
    
    return Stack(
      children: _particles.map((particle) {
        final double distance = particle.speed * progress * 140.0;
        final double dx = math.cos(particle.angle) * distance;
        final double dy = math.sin(particle.angle) * distance;
        
        final double opacity = (1.0 - progress).clamp(0.0, 1.0);
        final double scale = 0.2 + (1.0 - progress) * 0.8;
        
        return Positioned(
          left: 150.0 + dx - (particle.size / 2),
          top: 150.0 + dy - (particle.size / 2),
          child: Opacity(
            opacity: opacity,
            child: Transform.scale(
              scale: scale,
              child: Icon(
                particle.icon,
                size: particle.size,
                color: particle.color,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    const isDark = true;
    final primaryColor = AppColors.primary;
    
    _ensureParticlesInitialized(primaryColor);

    return Theme(
      data: AppTheme.darkTheme,
      child: Scaffold(
        backgroundColor: const Color(0xFF070B13),
      body: Stack(
        children: [
          // 1. Dynamic background lines pattern (low opacity)
          Positioned.fill(
            child: Opacity(
              opacity: isDark ? 0.06 : 0.10,
              child: Image.asset(
                'assets/images/splash_padded.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          
          // 2. Animated target, ripples, particles, and logo
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  height: 300,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Target reticle with glowing neon lines
                      AnimatedBuilder(
                        animation: _animationController,
                        builder: (context, _) {
                          return CustomPaint(
                            size: const Size(300, 300),
                            painter: TargetReticlePainter(
                              rotationAngle: _targetRotation.value,
                              lockProgress: _targetLock.value,
                              color: primaryColor,
                            ),
                          );
                        },
                      ),
                      
                      // Expandable wave ripples
                      AnimatedBuilder(
                        animation: _animationController,
                        builder: (context, _) {
                          return CustomPaint(
                            size: const Size(300, 300),
                            painter: RipplePainter(
                              progress: _rippleProgress.value,
                              color: primaryColor,
                            ),
                          );
                        },
                      ),
                      
                      // Particles explosion
                      AnimatedBuilder(
                        animation: _animationController,
                        builder: (context, _) {
                          return _buildParticles(_particleBlast.value, primaryColor);
                        },
                      ),
                      
                      // Logo scale-up with continuous breathing glow
                      AnimatedBuilder(
                        animation: _animationController,
                        builder: (context, _) {
                          return Transform.scale(
                            scale: _logoScale.value,
                            child: Opacity(
                              opacity: _logoOpacity.value,
                              child: AnimatedBuilder(
                                animation: _glowController,
                                builder: (context, child) {
                                  // Breathing glow parameters
                                  final double glowRadius = 16.0 + _glowController.value * 20.0;
                                  final double glowSpread = 1.0 + _glowController.value * 3.0;
                                  
                                  return Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white,
                                      boxShadow: [
                                        BoxShadow(
                                          color: primaryColor.withOpacity(isDark ? 0.6 : 0.35),
                                          blurRadius: glowRadius,
                                          spreadRadius: glowSpread,
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(50),
                                      child: Image.asset(
                                        'assets/images/logo.png',
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 12),
                
                // Brand Text (Slides, Fades & Gradient Shader)
                AnimatedBuilder(
                  animation: _animationController,
                  builder: (context, _) {
                    return Opacity(
                      opacity: _textFade.value,
                      child: Transform.translate(
                        offset: Offset(0.0, _textSlide.value),
                        child: ShaderMask(
                          shaderCallback: (bounds) => LinearGradient(
                            colors: [
                              Colors.white,
                              primaryColor.withOpacity(0.85),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ).createShader(bounds),
                          child: Text(
                            'NISHAN',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 8,
                              fontFamily: 'Outfit',
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 52),
                
                // Loader Indicator (Fades in at the end)
                AnimatedBuilder(
                  animation: _animationController,
                  builder: (context, _) {
                    return Opacity(
                      opacity: _loaderFade.value,
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                          strokeWidth: 2.0,
                          backgroundColor: primaryColor.withOpacity(0.12),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}

// Data model for custom particle animation
class SplashParticle {
  final IconData icon;
  final double angle;
  final double speed;
  final double size;
  final Color color;

  SplashParticle({
    required this.icon,
    required this.angle,
    required this.speed,
    required this.size,
    required this.color,
  });
}

// Custom Painter for rotating reticle scope
class TargetReticlePainter extends CustomPainter {
  final double rotationAngle;
  final double lockProgress;
  final Color color;

  TargetReticlePainter({
    required this.rotationAngle,
    required this.lockProgress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = 86.0;
    // Shrinks down to baseRadius
    final radius = baseRadius + (60.0 * (1.0 - lockProgress));
    
    // Core stroke paint
    final corePaint = Paint()
      ..color = color.withOpacity(0.9 * (1.0 - lockProgress * 0.8))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Glowing thick background paint for neon look
    final glowPaint = Paint()
      ..color = color.withOpacity(0.25 * (1.0 - lockProgress * 0.8))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;

    final dashPaint = Paint()
      ..color = color.withOpacity(0.12 * (1.0 - lockProgress))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw reference dashed circles if not fully locked in
    if (lockProgress < 0.95) {
      canvas.drawCircle(center, radius + 24, dashPaint);
      canvas.drawCircle(center, radius - 24, dashPaint);
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotationAngle);

    final cornerLength = 16.0;

    // Draw 4 corner reticles
    for (int i = 0; i < 4; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 2);
      
      // Draw perpendicular bracket (glow then core)
      canvas.drawLine(Offset(radius, -cornerLength), Offset(radius, cornerLength), glowPaint);
      canvas.drawLine(Offset(radius, -cornerLength), Offset(radius, cornerLength), corePaint);
      
      // Draw indicator pointing inwards (glow then core)
      canvas.drawLine(Offset(radius - cornerLength, 0), Offset(radius, 0), glowPaint);
      canvas.drawLine(Offset(radius - cornerLength, 0), Offset(radius, 0), corePaint);
      
      canvas.restore();
    }
    
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant TargetReticlePainter oldDelegate) {
    return oldDelegate.rotationAngle != rotationAngle ||
        oldDelegate.lockProgress != lockProgress ||
        oldDelegate.color != color;
  }
}

// Custom Painter for wave ripple effect on target lock
class RipplePainter extends CustomPainter {
  final double progress;
  final Color color;

  RipplePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;
    
    final center = Offset(size.width / 2, size.height / 2);
    
    // Wave 1
    final double radius1 = 50.0 + progress * 100.0;
    final double opacity1 = (1.0 - progress).clamp(0.0, 1.0) * 0.45;
    final paint1 = Paint()
      ..color = color.withOpacity(opacity1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius1, paint1);
    
    // Wave 2 (delayed by 20%)
    if (progress > 0.2) {
      final double progress2 = (progress - 0.2) / 0.8;
      final double radius2 = 50.0 + progress2 * 100.0;
      final double opacity2 = (1.0 - progress2).clamp(0.0, 1.0) * 0.25;
      final paint2 = Paint()
        ..color = color.withOpacity(opacity2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(center, radius2, paint2);
    }
  }

  @override
  bool shouldRepaint(covariant RipplePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

