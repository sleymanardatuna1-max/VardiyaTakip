import 'package:flutter_test/flutter_test.dart';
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

    test('Geçersiz saat formatında (regex dışı) hata fırlatır', () {
      const invalidTimeJson = '''
      {
        "status": "ok",
        "gunler": [
          {"tur": "Gündüz", "saat": "8-16"}
        ]
      }
      ''';

      expect(
        () => AIService.parseAndValidateShiftJson(invalidTimeJson),
        throwsA(isA<AIServiceException>().having(
          (e) => e.message,
          'message',
          contains('çalışma saatleri anlaşılamadı'),
        )),
      );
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
}
