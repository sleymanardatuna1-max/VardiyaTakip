import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:url_launcher/url_launcher.dart';
import '../models.dart';
import 'analytics_service.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
const _widgetChannel = MethodChannel('com.vardiya.widget/update');

/// Ana ekran widget'ı şimdilik yalnızca Android'de var (iOS'ta yerel taraf yok).
bool get _widgetDestekli => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<void> _widgetGonder(Map<String, dynamic> veri) async {
  if (!_widgetDestekli) return;
  await _widgetChannel.invokeMethod('updateWidgetData', veri);
}

class ShiftService {
  static final ShiftService _instance = ShiftService._internal();
  factory ShiftService() => _instance;
  ShiftService._internal();

  ShiftCalculator? calculator;
  Map<String, double> mesaiKayitlari = {};
  List<String> kayitliOzelDongu = [];
  bool kayitliDonguTekrarEtsin = true;
  Map<String, String> gunlukDegisiklikler = {};
  bool _hasConfiguredShift = false;
  bool get hasConfiguredShift => _hasConfiguredShift;

  /// Test edilebilir bildirim zamanı hesaplayıcı
  static DateTime hesaplaBildirimZamani(DateTime baslangic, int oncesiSaat) {
    return baslangic.subtract(Duration(hours: oncesiSaat));
  }

  /// Test edilebilir bildirim metni oluşturucu
  static String bildirimMetniOlustur(String vardiya, int oncesiSaat) {
    final temizVardiya = vardiya.replaceAll('\n', ' ');
    return '$temizVardiya vardiyanız $oncesiSaat saat sonra başlıyor!';
  }

  Future<int> getBildirimOncesiSaat() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('bildirim_oncesi_saat') ?? 2;
  }

  Future<void> setBildirimOncesiSaat(int saat) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('bildirim_oncesi_saat', saat);
    await gelecekBildirimleriKur();
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    final mesaiString = prefs.getString('mesai_verileri');
    if (mesaiString != null) {
      mesaiKayitlari = Map<String, double>.from(jsonDecode(mesaiString));
    }

    final kayitliTarih = prefs.getString('baslangic_tarihi');
    final kayitliSistemIndex = prefs.getInt('vardiya_sistemi') ?? 0;
    kayitliDonguTekrarEtsin = prefs.getBool('dongu_tekrar_etsin') ?? true;

    final ozelDonguString = prefs.getString('ozel_dongu');
    if (ozelDonguString != null) {
      kayitliOzelDongu = List<String>.from(jsonDecode(ozelDonguString));
    }

    final degisiklikString = prefs.getString('gunluk_degisiklikler');
    if (degisiklikString != null) {
      try {
        gunlukDegisiklikler = Map<String, String>.from(jsonDecode(degisiklikString));
      } catch (e) {
        debugPrint('gunluk_degisiklikler okunamadı: $e');
        gunlukDegisiklikler = {};
      }
    }

    VardiyaSistemi kayitliSistem = (kayitliSistemIndex >= 0 && kayitliSistemIndex < VardiyaSistemi.values.length)
        ? VardiyaSistemi.values[kayitliSistemIndex]
        : VardiyaSistemi.sistem12_24;

    if (kayitliTarih != null) {
      _hasConfiguredShift = true;
      calculator = ShiftCalculator(
        DateTime.parse(kayitliTarih),
        kayitliSistem,
        ozelDongu: kayitliOzelDongu,
        donguTekrarEtsin: kayitliDonguTekrarEtsin,
        gunlukDegisiklikler: gunlukDegisiklikler,
      );
    } else {
      _hasConfiguredShift = false;
      calculator = ShiftCalculator(DateTime.now(), VardiyaSistemi.sistem12_24, gunlukDegisiklikler: gunlukDegisiklikler);
    }
  }

  Future<void> saveSettings(DateTime initialDate, VardiyaSistemi system, List<String> customCycle, {bool donguTekrarEtsin = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('baslangic_tarihi', initialDate.toIso8601String());
    await prefs.setInt('vardiya_sistemi', system.index);
    await prefs.setString('ozel_dongu', jsonEncode(customCycle));
    await prefs.setBool('dongu_tekrar_etsin', donguTekrarEtsin);

    _hasConfiguredShift = true;
    kayitliOzelDongu = List.from(customCycle);
    kayitliDonguTekrarEtsin = donguTekrarEtsin;
    calculator = ShiftCalculator(
      initialDate,
      system,
      ozelDongu: kayitliOzelDongu,
      donguTekrarEtsin: donguTekrarEtsin,
      gunlukDegisiklikler: gunlukDegisiklikler,
    );
  }

  /// Tek bir günün vardiyasını elle değiştirir. [deger] null ise gün plana döner.
  /// Değer biçimi: "Tür" veya "Tür|HH:mm - HH:mm" (bkz. [GunTuru]).
  Future<void> saveGunlukDegisiklik(DateTime tarih, String? deger) async {
    final key = ShiftCalculator.gunKey(tarih);
    if (deger == null || deger.isEmpty) {
      gunlukDegisiklikler.remove(key);
    } else {
      gunlukDegisiklikler[key] = deger;
      AnalyticsService.logGunDuzenlendi(deger.split('|')[0]);
    }
    calculator?.gunlukDegisiklikler = gunlukDegisiklikler;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gunluk_degisiklikler', jsonEncode(gunlukDegisiklikler));

    // Widget ve hatırlatıcılar yeni vardiyaya göre yeniden kurulsun
    await widgetGuncelle();
    await gelecekBildirimleriKur();
  }

  Future<void> saveMesai(String tarihKey, double? saat) async {
    if (saat != null && saat > 0) {
      mesaiKayitlari[tarihKey] = saat;
      AnalyticsService.logMesaiEklendi();
    } else {
      mesaiKayitlari.remove(tarihKey);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mesai_verileri', jsonEncode(mesaiKayitlari));
  }

  Future<void> clearUserData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('baslangic_tarihi');
    await prefs.remove('vardiya_sistemi');
    await prefs.remove('ozel_dongu');
    await prefs.remove('dongu_tekrar_etsin');
    await prefs.remove('mesai_verileri');
    await prefs.remove('saatlik_ucret');
    await prefs.remove('mesai_carpan');
    await prefs.remove('onboarding_tamam');
    await prefs.remove('gunluk_degisiklikler');

    _hasConfiguredShift = false;
    mesaiKayitlari.clear();
    kayitliOzelDongu.clear();
    kayitliDonguTekrarEtsin = true;
    gunlukDegisiklikler = {};
    calculator = ShiftCalculator(DateTime.now(), VardiyaSistemi.sistem12_24);

    try {
      await flutterLocalNotificationsPlugin.cancelAll();
      await _widgetGonder({});
    } catch (e) {
      debugPrint('clearUserData widget/bildirim temizleme hatası: $e');
    }
  }

  Future<void> clearAllData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    _hasConfiguredShift = false;
    mesaiKayitlari.clear();
    kayitliOzelDongu.clear();
    kayitliDonguTekrarEtsin = true;
    gunlukDegisiklikler = {};
    calculator = ShiftCalculator(DateTime.now(), VardiyaSistemi.sistem12_24);

    try {
      await flutterLocalNotificationsPlugin.cancelAll();
      await _widgetGonder({});
    } catch (e) {
      debugPrint('clearAllData widget/bildirim temizleme hatası: $e');
    }
  }

  Future<void> widgetGuncelle() async {
    if (calculator == null || !_widgetDestekli) return;
    try {
      Map<String, dynamic> gelecekVardiyalar = {};
      DateTime bugun = DateTime.now();
      for (int i = 0; i < 180; i++) {
        DateTime hedef = bugun.add(Duration(days: i));
        String tarihKey = "${hedef.year}-${hedef.month.toString().padLeft(2, '0')}-${hedef.day.toString().padLeft(2, '0')}";
        String vardiyaMetni = calculator!.getShiftType(hedef);
        String tur = 'tatil';
        if (vardiyaMetni.contains('Boş') || vardiyaMetni.contains('Veri Yok')) {
          tur = 'bos';
        } else if (vardiyaMetni.contains('Yıllık İzin')) {
          tur = 'izin';
        } else if (vardiyaMetni.contains('Raporlu')) {
          tur = 'rapor';
        } else if (vardiyaMetni.contains('Gündüz')) {
          tur = 'gunduz';
        } else if (vardiyaMetni.contains('Akşam')) {
          tur = 'aksam';
        } else if (vardiyaMetni.contains('Gece')) {
          tur = 'gece';
        } else if (vardiyaMetni.contains('Nöbet')) {
          tur = 'nobet';
        }
        gelecekVardiyalar[tarihKey] = {
          'vardiya': vardiyaMetni.replaceAll('\n', ' '),
          'tur': tur
        };
      }
      await _widgetGonder(gelecekVardiyalar);
    } catch (e) {
      debugPrint('widgetGuncelle hatası: $e');
    }
  }

  Future<void> gelecekBildirimleriKur() async {
    try {
      await flutterLocalNotificationsPlugin.cancelAll();
      if (calculator == null) return;

      final oncesiSaat = await getBildirimOncesiSaat();
      if (oncesiSaat <= 0) {
        // Bildirimler kullanıcı tarafından kapatılmış
        return;
      }

      final timeRegex = RegExp(r'(\d{1,2}):(\d{2})');

      for (int i = 0; i < 45; i++) {
        try {
          DateTime kontrolGunu = DateTime.now().add(Duration(days: i));
          String vardiya = calculator!.getShiftType(kontrolGunu);

          if (vardiya.contains("Tatil") || vardiya.contains("Boş") || vardiya.contains("İstirahat")) {
            continue;
          }

          int? baslangicSaat;
          int? baslangicDakika;

          final match = timeRegex.firstMatch(vardiya);
          if (match != null) {
            baslangicSaat = int.tryParse(match.group(1)!);
            baslangicDakika = int.tryParse(match.group(2)!);
          }

          if (baslangicSaat == null || baslangicDakika == null) {
            if (vardiya.contains("Nöbet")) {
              baslangicSaat = 8;
              baslangicDakika = 0;
            } else if (vardiya.contains("Gündüz")) {
              baslangicSaat = 8;
              baslangicDakika = 0;
            } else if (vardiya.contains("Akşam")) {
              baslangicSaat = 16;
              baslangicDakika = 0;
            } else if (vardiya.contains("Gece")) {
              baslangicSaat = 20;
              baslangicDakika = 0;
            } else {
              continue;
            }
          }

          // Vardiya başlangıç zamanı
          DateTime vardiyaBaslangici = DateTime(
            kontrolGunu.year,
            kontrolGunu.month,
            kontrolGunu.day,
            baslangicSaat,
            baslangicDakika,
          );

          DateTime bildirimZamani = hesaplaBildirimZamani(vardiyaBaslangici, oncesiSaat);

          if (bildirimZamani.isAfter(DateTime.now())) {
            await flutterLocalNotificationsPlugin.zonedSchedule(
              i,
              'Vardiya Hatırlatıcı',
              bildirimMetniOlustur(vardiya, oncesiSaat),
              tz.TZDateTime.from(bildirimZamani, tz.local),
              const NotificationDetails(
                android: AndroidNotificationDetails(
                  'vardiya_kanali',
                  'Vardiya Bildirimleri',
                  importance: Importance.max,
                  priority: Priority.high,
                ),
                iOS: DarwinNotificationDetails(),
              ),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            );
          }
        } catch (e) {
          debugPrint('Günlük bildirim planlama hatası (gün $i): $e');
        }
      }
    } catch (e) {
      debugPrint('gelecekBildirimleriKur genel hatası: $e');
    }
  }

  /// Android 13+ ve sistem bildirim izninin aktif olup olmadığını sorgular.
  Future<bool> bildirimIzniVarMi() async {
    try {
      final androidPlugin = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final bool? enabled = await androidPlugin?.areNotificationsEnabled();
      return enabled ?? true;
    } catch (e) {
      debugPrint('bildirimIzniVarMi hatası: $e');
      return true;
    }
  }

  /// Bildirim izni talep eder (Android 13+ ve iOS).
  Future<bool> bildirimIzniniIste() async {
    try {
      final androidPlugin = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final iosPlugin = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      final bool? granted = androidPlugin != null
          ? await androidPlugin.requestNotificationsPermission()
          : await iosPlugin?.requestPermissions(alert: true, badge: true, sound: true);
      final bool izinVerildi = granted ?? false;
      await AnalyticsService.logBildirimIzni(izinVerildi);
      return izinVerildi;
    } catch (e) {
      debugPrint('bildirimIzniniIste hatası: $e');
      return false;
    }
  }

  /// Kullanıcıyı sistem bildirim ayarlarına yönlendirir.
  Future<void> bildirimAyarlariniAc() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        // iOS: uygulamanın Ayarlar sayfası (bildirim izni oradan açılır)
        await launchUrl(Uri.parse('app-settings:'));
        return;
      }
      await _widgetChannel.invokeMethod('openNotificationSettings');
    } catch (e) {
      debugPrint('bildirimAyarlariniAc hatası: $e');
    }
  }

  String sistemAdiGetir(VardiyaSistemi sistem) {
    switch (sistem) {
      case VardiyaSistemi.sistem12_24: return "12/24 (1 Gündüz, 1 Gece, 1 Tatil)";
      case VardiyaSistemi.sistem12_36: return "12/36 (1 Gündüz, 1 Gece, 2 Tatil)";
      case VardiyaSistemi.sistem24_48: return "24/48 (24 Saat Nöbet, 2 Tatil)";
      case VardiyaSistemi.ikiGunduz_ikiGece_ikiTatil: return "2'li Sistem (2 Gündüz, 2 Gece, 2 Tatil)";
      case VardiyaSistemi.ozelDuzen: return "Özel Vardiya (Kendin Yarat)";
    }
  }

  String ayIsmiGetir(int ay) {
    const aylar = ["Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"];
    return aylar[ay - 1];
  }

  String gunIsmiGetir(int haftaninGunu) {
    const gunler = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"];
    return gunler[haftaninGunu - 1];
  }

  IconData ikonGetir(String vardiya) {
    if (vardiya.contains("Yıllık İzin")) return Icons.beach_access;
    if (vardiya.contains("Raporlu")) return Icons.medical_services;
    if (vardiya.contains("Gündüz")) return Icons.wb_sunny;
    if (vardiya.contains("Akşam")) return Icons.wb_twilight;
    if (vardiya.contains("Gece")) return Icons.nightlight_round;
    if (vardiya.contains("Nöbet")) return Icons.local_hospital;
    if (vardiya.contains("Tatil")) return Icons.weekend;
    return Icons.help_outline;
  }

  Color ikonRengiGetir(String vardiya) {
    if (vardiya.contains("Yıllık İzin")) return const Color(0xFF26C6DA);
    if (vardiya.contains("Raporlu")) return const Color(0xFFEF5350);
    if (vardiya.contains("Gündüz")) return const Color(0xFFFFB74D);
    if (vardiya.contains("Akşam")) return const Color(0xFFFF8A65);
    if (vardiya.contains("Gece")) return const Color(0xFF42A5F5);
    if (vardiya.contains("Nöbet")) return const Color(0xFFAB47BC);
    if (vardiya.contains("Tatil")) return const Color(0xFF66BB6A);
    return const Color(0xFFBDBDBD);
  }

  Color noktaRengiGetir(String vardiya) {
    if (vardiya.contains("Yıllık İzin")) return const Color(0xFF26C6DA);
    if (vardiya.contains("Raporlu")) return const Color(0xFFEF5350);
    if (vardiya.contains("Gündüz")) return const Color(0xFFFFB74D);
    if (vardiya.contains("Akşam")) return const Color(0xFFFF8A65);
    if (vardiya.contains("Gece")) return const Color(0xFF42A5F5);
    if (vardiya.contains("Nöbet")) return const Color(0xFFAB47BC);
    if (vardiya.contains("Tatil")) return const Color(0xFF66BB6A);
    return const Color(0xFF9E9E9E);
  }
}
