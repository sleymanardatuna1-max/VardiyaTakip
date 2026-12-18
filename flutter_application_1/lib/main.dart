import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'firebase_options.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';
import 'main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/shift_service.dart';
import 'services/ai_service.dart';
import 'services/apple_auth.dart';
import 'constants.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeDateFormatting('tr_TR', null);
    await initializeDateFormatting('tr', null);
    Intl.defaultLocale = 'tr_TR';
  } catch (e) {
    debugPrint('initializeDateFormatting hatası: $e');
  }
  
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Crashlytics hata yakalama yapılandırması
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
  if (kDebugMode) {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(false);
  }

  // App Check: Debug modunda debug provider, release modunda Play Integrity
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode ? AndroidDebugProvider() : AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode ? AppleDebugProvider() : AppleDeviceCheckProvider(),
    );
  } catch (e) {
    debugPrint('App Check etkinleştirme hatası: $e');
  }

  // Firebase Remote Config: Gemini model ve özellik kontrolü (bloklamadan unawaited)
  try {
    final remoteConfig = FirebaseRemoteConfig.instance;
    await remoteConfig.setDefaults(const {
      'gemini_model': kDefaultGeminiModel,
      'ai_enabled': true,
      'ai_gunluk_limit': 10,
    });
    // setDefaults sonrası hemen ilk değerlerle yapılandır (sıfır bekleme)
    AIService.setupFromRemoteConfig(remoteConfig);

    await remoteConfig.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 5),
      minimumFetchInterval: kDebugMode ? const Duration(minutes: 1) : const Duration(hours: 1),
    ));

    // fetchAndActivate unawaited arka planda çalışsın, bitince tekrar güncellesin
    unawaited(
      remoteConfig.fetchAndActivate().then((_) {
        AIService.setupFromRemoteConfig(remoteConfig);
      }).catchError((e) {
        debugPrint('Arka plan Remote Config güncelleme hatası: $e');
      }),
    );
  } catch (e) {
    debugPrint('Remote Config başlatma hatası: $e');
  }
  
  tz.initializeTimeZones(); 
  tz.setLocalLocation(tz.getLocation('Europe/Istanbul')); 

  const initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/launcher_icon');
  // iOS ayarı zorunlu: verilmezse eklenti iOS'ta açılışta hata fırlatır.
  // İzin burada değil, kullanıcı vardiyasını kaydettiğinde (bildirimIzniniIste) istenir.
  const initializationSettingsDarwin = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );
  const initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
    iOS: initializationSettingsDarwin,
  );
  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  await ShiftService().loadSettings();

  runApp(const VardiyaApp()); 
}

class VardiyaApp extends StatelessWidget {
  const VardiyaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Vardiya Takip',
      theme: AppTheme.darkTheme,
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('tr', 'TR'),
        Locale('tr'),
        Locale('en', 'US'),
      ],
      locale: const Locale('tr', 'TR'),
      home: const AuthYonetici(), 
    );
  }
}

class AuthYonetici extends StatelessWidget {
  const AuthYonetici({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
          );
        }
        if (snapshot.hasData) return const BaslangicYonlendirici();
        return const GirisEkrani();
      },
    );
  }
}

class BaslangicYonlendirici extends StatelessWidget {
  const BaslangicYonlendirici({super.key});

  Future<bool> _onboardingGerekiyorMu() async {
    final prefs = await SharedPreferences.getInstance();
    final bool onboardingTamam = prefs.getBool('onboarding_tamam') ?? false;
    final String? baslangicTarihi = prefs.getString('baslangic_tarihi');
    return !onboardingTamam && baslangicTarihi == null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _onboardingGerekiyorMu(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: AppTheme.primaryColor)),
          );
        }
        if (snapshot.data == true) {
          return const OnboardingScreen();
        }
        return const MainScreen();
      },
    );
  }
}

class GirisEkrani extends StatefulWidget {
  const GirisEkrani({super.key});
  @override
  State<GirisEkrani> createState() => _GirisEkraniState();
}

class _GirisEkraniState extends State<GirisEkrani> {
  bool _yukleniyor = false;

  Future<void> _googleIleGirisYap() async {
    setState(() => _yukleniyor = true);
    try {
      final GoogleSignInAccount? googleUser = await getGoogleSignIn().signIn();
      if (googleUser == null) {
        setState(() => _yukleniyor = false);
        return;
      }
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(getAuthErrorMessage(e))),
        );
      }
      setState(() => _yukleniyor = false);
    }
  }

  Future<void> _appleIleGirisYap() async {
    setState(() => _yukleniyor = true);
    try {
      await appleIleGirisYap();
    } catch (e) {
      if (mounted && !appleIptalMi(e)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(getAuthErrorMessage(e))),
        );
      }
      if (mounted) setState(() => _yukleniyor = false);
    }
  }

  Future<void> _misafirOlarakGirisYap() async {
    setState(() => _yukleniyor = true);
    try {
      await FirebaseAuth.instance.signInAnonymously();
    } catch (e) {
      debugPrint('Misafir girişi hatası (çevrimdışı modda devam ediliyor): $e');
      // Çevrimdışı ilk açılış: Firebase bağlantısı kurulamazsa kullanıcıyı engelleme, yerel modda devam et
      if (mounted) {
        final prefs = await SharedPreferences.getInstance();
        final bool onboardingTamam = prefs.getBool('onboarding_tamam') ?? false;
        final String? baslangicTarihi = prefs.getString('baslangic_tarihi');
        final Widget hedef = (!onboardingTamam && baslangicTarihi == null)
            ? const OnboardingScreen()
            : const MainScreen();
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => hedef),
          );
        }
        return;
      }
    } finally {
      if (mounted) {
        setState(() => _yukleniyor = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.calendar_month_outlined, size: 100, color: AppTheme.primaryColor),
                const SizedBox(height: 30),
                const Text("Vardiya Takip", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                const Text("Vardiyalarınız bu cihazda saklanır,\nhiçbir vardiyayı kaçırmayın.", textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: Colors.white70, height: 1.5)),
                const SizedBox(height: 50),
                _yukleniyor 
                  ? const CircularProgressIndicator(color: AppTheme.primaryColor)
                  : Column(
                      children: [
                        // Birincil Buton: Hemen Başla (Misafir Girişi)
                        SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                              elevation: 0,
                            ),
                            onPressed: _misafirOlarakGirisYap,
                            child: const Text(
                              "Hemen Başla",
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        // iOS: Apple ile Giriş (App Store kuralı 4.8)
                        if (appleGirisiVar) ...[
                          SizedBox(
                            width: double.infinity,
                            height: 55,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                                elevation: 0,
                              ),
                              icon: const Icon(Icons.apple, color: Colors.black, size: 24),
                              label: const Text(
                                "Apple ile Giriş Yap",
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black),
                              ),
                              onPressed: _appleIleGirisYap,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        // İkincil Buton: Google ile Giriş Yap
                        SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white30),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                            icon: const Icon(Icons.mail_outline, color: Colors.white70),
                            label: const Text(
                              "Google ile Giriş Yap",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                            onPressed: _googleIleGirisYap,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          "Hesabını bağlarsan ileride yedekleme özelliğinden yararlanabilirsin.",
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.white54),
                        ),
                      ],
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}