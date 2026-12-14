import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

class AnalyticsService {
  static final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  /// Onboarding tamamlandığında çağrılır (yontem: 'foto', 'manuel', 'atla')
  static Future<void> logOnboardingTamam(String yontem) async {
    try {
      await _analytics.logEvent(
        name: 'onboarding_tamam',
        parameters: {
          'yontem': yontem,
        },
      );
    } catch (e) {
      debugPrint('Analytics logOnboardingTamam hatası: $e');
    }
  }

  /// Çizelge fotoğrafı analizi başlatıldığında çağrılır
  static Future<void> logFotoTaramaBasladi() async {
    try {
      await _analytics.logEvent(name: 'foto_tarama_basladi');
    } catch (e) {
      debugPrint('Analytics logFotoTaramaBasladi hatası: $e');
    }
  }

  /// Çizelge fotoğrafı analizi başarıyla tamamlandığında çağrılır
  static Future<void> logFotoTaramaBasarili() async {
    try {
      await _analytics.logEvent(name: 'foto_tarama_basarili');
    } catch (e) {
      debugPrint('Analytics logFotoTaramaBasarili hatası: $e');
    }
  }

  /// Çizelge fotoğrafı analizi hata verdiğinde çağrılır (PII içermez, sadece hata kategorisi)
  static Future<void> logFotoTaramaHata(String hataTuru) async {
    try {
      await _analytics.logEvent(
        name: 'foto_tarama_hata',
        parameters: {
          'hata_turu': hataTuru,
        },
      );
    } catch (e) {
      debugPrint('Analytics logFotoTaramaHata hatası: $e');
    }
  }

  /// Bildirim izni durumu değiştiğinde çağrılır
  static Future<void> logBildirimIzni(bool verildi) async {
    try {
      await _analytics.logEvent(
        name: 'bildirim_izni',
        parameters: {
          'verildi': verildi ? 1 : 0,
        },
      );
    } catch (e) {
      debugPrint('Analytics logBildirimIzni hatası: $e');
    }
  }

  /// Kullanıcı mesai kaydı eklediğinde çağrılır
  static Future<void> logMesaiEklendi() async {
    try {
      await _analytics.logEvent(name: 'mesai_eklendi');
    } catch (e) {
      debugPrint('Analytics logMesaiEklendi hatası: $e');
    }
  }

  /// Kullanıcı tek bir günün vardiyasını elle değiştirdiğinde çağrılır
  static Future<void> logGunDuzenlendi(String tur) async {
    try {
      await _analytics.logEvent(name: 'gun_duzenlendi', parameters: {'tur': tur});
    } catch (e) {
      debugPrint('Analytics logGunDuzenlendi hatası: $e');
    }
  }

  /// Kullanıcı aylık PDF takvimini paylaştığında çağrılır
  static Future<void> logPdfPaylasildi() async {
    try {
      await _analytics.logEvent(name: 'pdf_paylasildi');
    } catch (e) {
      debugPrint('Analytics logPdfPaylasildi hatası: $e');
    }
  }

  /// Kullanıcı Google hesabını bağladığında çağrılır
  static Future<void> logHesapBaglandi() async {
    try {
      await _analytics.logEvent(name: 'hesap_baglandi');
    } catch (e) {
      debugPrint('Analytics logHesapBaglandi hatası: $e');
    }
  }
}
