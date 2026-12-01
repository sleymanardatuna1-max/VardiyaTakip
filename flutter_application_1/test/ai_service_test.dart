import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vardiya_takip/services/ai_service.dart';

void main() {
  group('AIService.parseAndValidateShiftJson Unit Tests', () {
    test('Geçerli JSON çıktısı başarıyla ayrıştırılır', () {
      const validJson = '''
      {
        "status": "ok",
        "gunler": [
          {"tur": "Gündüz", "saat": "08:00-16:00"},
          {"tur": "Akşam", "saat": "16:00-00:00"},
          {"tur": "Gece", "saat": "00:00-08:00"},
          {"tur": "Tatil", "saat": ""}
        ]
      }
      ''';

      final result = AIService.parseAndValidateShiftJson(validJson);
      expect(result, [
        'Gündüz|08:00-16:00',
        'Akşam|16:00-00:00',
        'Gece|00:00-08:00',
        'Tatil',
      ]);
    });

    test('Markdown kod bloğu (```json) ile sarılmış yanıt temizlenir ve ayrıştırılır', () {
      const markdownJson = '''
      ```json
      {
        "status": "ok",
        "gunler": [
          {"tur": "Gündüz", "saat": "08:00-20:00"},
          {"tur": "Tatil", "saat": ""}
        ]
      }
      ```
      ''';

      final result = AIService.parseAndValidateShiftJson(markdownJson);
      expect(result, [
        'Gündüz|08:00-20:00',
        'Tatil',
      ]);
    });

    test('Saat alanı boş olan vardiya sadece tür adı olarak döner', () {
      const jsonWithoutHours = '''
      {
        "status": "ok",
        "gunler": [
          {"tur": "Gündüz", "saat": ""},
          {"tur": "Gece", "saat": ""}
        ]
      }
      ''';

      final result = AIService.parseAndValidateShiftJson(jsonWithoutHours);
      expect(result, ['Gündüz', 'Gece']);
    });

    test('Bozuk JSON formatında AIServiceException fırlatır', () {
      const brokenJson = '{ status: ok, gunler: [';
      expect(
        () => AIService.parseAndValidateShiftJson(brokenJson),
        throwsA(isA<AIServiceException>().having(
          (e) => e.message,
          'message',
          contains('Çizelge okunamadı'),
        )),
      );
    });

    test('status "okunamadi" olduğunda anlamlı hata mesajı verir', () {
      const unreadableJson = '''
      {
        "status": "okunamadi",
        "gunler": []
      }
      ''';

      expect(
        () => AIService.parseAndValidateShiftJson(unreadableJson),
        throwsA(isA<AIServiceException>().having(
          (e) => e.message,
          'message',
          contains('Çizelge okunamadı, daha net bir fotoğraf deneyin'),
        )),
      );
    });

    test('status "belirsiz_kisi" olduğunda AmbiguousPersonException fırlatır', () {
      const ambiguousPersonJson = '''
      {
        "status": "belirsiz_kisi",
        "gunler": []
      }
      ''';

      expect(
        () => AIService.parseAndValidateShiftJson(ambiguousPersonJson),
        throwsA(isA<AmbiguousPersonException>().having(
          (e) => e.message,
          'message',
          contains('Çizelgede birden fazla kişi var, adını yazın'),
        )),
      );
    });

    test('Boş gunler listesi verildiğinde hata fırlatır', () {
      const emptyDaysJson = '''
      {
        "status": "ok",
        "gunler": []
      }
      ''';

      expect(
        () => AIService.parseAndValidateShiftJson(emptyDaysJson),
        throwsA(isA<AIServiceException>()),
      );
    });

    test('62 günden uzun liste verildiğinde hata fırlatır', () {
      final days = List.generate(63, (_) => '{"tur": "Tatil", "saat": ""}').join(',');
      final longJson = '{"status": "ok", "gunler": [$days]}';

      expect(
        () => AIService.parseAndValidateShiftJson(longJson),
        throwsA(isA<AIServiceException>()),
      );
    });

    test('Bir günün saati bozuk olsa bile diğer günler döner ve bozuk gün saatsiz gelir', () {
      const mixedTimeJson = '''
      {
        "status": "ok",
        "gunler": [
          {"tur": "Gündüz", "saat": "8-16"},
          {"tur": "Akşam", "saat": "gecersiz-saat"},
          {"tur": "Gece", "saat": "25:00-26:00"}
        ]
      }
      ''';

      final result = AIService.parseAndValidateShiftJson(mixedTimeJson);
      expect(result, [
        'Gündüz|08:00-16:00',
        'Akşam',
        'Gece',
      ]);
    });

    test('Nöbet türü saat alanı verilse bile düz Nöbet olarak döner', () {
      const nobetJson = '''
      {
        "status": "ok",
        "gunler": [
          {"tur": "Nöbet", "saat": "08:00-08:00"},
          {"tur": "Tatil", "saat": ""},
          {"tur": "Nöbet", "saat": ""}
        ]
      }
      ''';

      final result = AIService.parseAndValidateShiftJson(nobetJson);
      expect(result, [
        'Nöbet',
        'Tatil',
        'Nöbet',
      ]);
    });

    test('Tanımsız vardiya türünde hata fırlatır', () {
      const invalidTypeJson = '''
      {
        "status": "ok",
        "gunler": [
          {"tur": "BilinmeyenVardiya", "saat": "08:00-16:00"}
        ]
      }
      ''';

      expect(
        () => AIService.parseAndValidateShiftJson(invalidTypeJson),
        throwsA(isA<AIServiceException>().having(
          (e) => e.message,
          'message',
          contains('geçersiz vardiya türü'),
        )),
      );
    });
  });

  group('AIService Günlük Tarama Limiti Testleri', () {
    test('İlk taramada sayaç 1 olur ve limit aşılmaz', () {
      final res = AIService.kontrolEtVeSayaciHesapla(
        kayitliTarih: null,
        bugunTarih: '2026-05-24',
        suankiSayi: 0,
        limit: 10,
      );
      expect(res.yeniSayi, 1);
      expect(res.limitAsildi, false);
    });

    test('Limit altındaki taramalarda sayaç artar ve limit aşılmaz', () {
      final res = AIService.kontrolEtVeSayaciHesapla(
        kayitliTarih: '2026-05-24',
        bugunTarih: '2026-05-24',
        suankiSayi: 5,
        limit: 10,
      );
      expect(res.yeniSayi, 6);
      expect(res.limitAsildi, false);
    });

    test('Limit dolduğunda limitAsildi true döner ve sayaç artmaz', () {
      final res = AIService.kontrolEtVeSayaciHesapla(
        kayitliTarih: '2026-05-24',
        bugunTarih: '2026-05-24',
        suankiSayi: 10,
        limit: 10,
      );
      expect(res.yeniSayi, 10);
      expect(res.limitAsildi, true);
    });

    test('Farklı güne geçildiğinde sayaç sıfırlanıp 1 olur', () {
      final res = AIService.kontrolEtVeSayaciHesapla(
        kayitliTarih: '2026-05-23',
        bugunTarih: '2026-05-24',
        suankiSayi: 10,
        limit: 10,
      );
      expect(res.yeniSayi, 1);
      expect(res.limitAsildi, false);
    });

    test('SharedPreferences ile limit dolunca checkDailyLimit AIServiceException fırlatır', () async {
      SharedPreferences.setMockInitialValues({
        'ai_tarama_tarihi': AIService.bugunTarihKey(),
        'ai_tarama_sayisi': 10,
      });
      AIService.setDailyLimitForTesting(10);

      expect(
        () => AIService.checkDailyLimit(),
        throwsA(isA<AIServiceException>().having(
          (e) => e.message,
          'message',
          contains('Bugünlük tarama hakkın doldu'),
        )),
      );
    });

    test('checkDailyLimit sayaç artırmaz, başarısız parse sonrası sayaç değişmez', () async {
      final bugun = AIService.bugunTarihKey();
      SharedPreferences.setMockInitialValues({
        'ai_tarama_tarihi': bugun,
        'ai_tarama_sayisi': 3,
      });
      AIService.setDailyLimitForTesting(10);

      await AIService.checkDailyLimit();
      expect(
        () => AIService.parseAndValidateShiftJson('{"status": "okunamadi", "gunler": []}'),
        throwsA(isA<AIServiceException>()),
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('ai_tarama_sayisi'), 3);
    });

    test('SharedPreferences ile başarılı tarama sonrası incrementDailyCount sayacı 1 artırır', () async {
      final bugun = AIService.bugunTarihKey();
      SharedPreferences.setMockInitialValues({
        'ai_tarama_tarihi': bugun,
        'ai_tarama_sayisi': 3,
      });
      AIService.setDailyLimitForTesting(10);

      await AIService.checkDailyLimit();
      await AIService.incrementDailyCount();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('ai_tarama_sayisi'), 4);
    });
  });

  group('AIService.normalizeSaat Unit Tests', () {
    test('Geçerli farklı saat biçimlerini HH:mm-HH:mm formatına çevirir', () {
      expect(AIService.normalizeSaat('08:00-16:00'), '08:00-16:00');
      expect(AIService.normalizeSaat('8:00-16:00'), '08:00-16:00');
      expect(AIService.normalizeSaat('08.00-16.00'), '08:00-16:00');
      expect(AIService.normalizeSaat('08:00 - 16:00'), '08:00-16:00');
      expect(AIService.normalizeSaat('08:00–16:00'), '08:00-16:00');
      expect(AIService.normalizeSaat('08:00—16:00'), '08:00-16:00');
      expect(AIService.normalizeSaat('08-16'), '08:00-16:00');
      expect(AIService.normalizeSaat('8-16'), '08:00-16:00');
    });

    test('24:00 değerini 00:00 olarak normalize eder', () {
      expect(AIService.normalizeSaat('16:00-24:00'), '16:00-00:00');
      expect(AIService.normalizeSaat('24:00-08:00'), '00:00-08:00');
      expect(AIService.normalizeSaat('16-24'), '16:00-00:00');
    });

    test('Aralık dışı veya çözülemeyen saatler için null döner', () {
      expect(AIService.normalizeSaat('25:00-26:00'), isNull);
      expect(AIService.normalizeSaat('24:30-08:00'), isNull);
      expect(AIService.normalizeSaat('08:60-16:00'), isNull);
      expect(AIService.normalizeSaat('99:99'), isNull);
      expect(AIService.normalizeSaat('çöp metin'), isNull);
      expect(AIService.normalizeSaat(''), isNull);
    });
  });
}
