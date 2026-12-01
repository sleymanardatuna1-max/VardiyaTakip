import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AIServiceException implements Exception {
  final String message;
  AIServiceException(this.message);

  @override
  String toString() => message;
}

class AmbiguousPersonException extends AIServiceException {
  AmbiguousPersonException([super.message = 'Çizelgede birden fazla kişi var, adını yazın']);
}

class AIService {
  static const String _defaultModelName = 'gemini-2.5-flash';
  static String _modelName = _defaultModelName;
  static bool _isAiEnabled = true;
  static const int _defaultDailyLimit = 10;
  static int _dailyLimit = _defaultDailyLimit;

  /// Remote Config'ten gelen değere göre özelliğin aktif olup olmadığını senkron döndürür.
  static bool get isAvailable => _isAiEnabled;

  /// Günlük AI tarama limiti (varsayılan 10)
  static int get dailyLimit => _dailyLimit;

  @visibleForTesting
  static void setDailyLimitForTesting(int limit) {
    _dailyLimit = limit;
  }

  // ignore: deprecated_member_use
  static FirebaseAI get _backend => FirebaseAI.vertexAI();

  /// main() içinde Remote Config yüklendikten sonra senkron okuma için değişkenleri günceller.
  static void setupFromRemoteConfig(FirebaseRemoteConfig remoteConfig) {
    try {
      final configModel = remoteConfig.getString('gemini_model').trim();
      _modelName = configModel.isNotEmpty ? configModel : _defaultModelName;
      _isAiEnabled = remoteConfig.getBool('ai_enabled');
      final limit = remoteConfig.getInt('ai_gunluk_limit');
      _dailyLimit = limit > 0 ? limit : _defaultDailyLimit;
      debugPrint('AIService Remote Config: model=$_modelName, ai_enabled=$_isAiEnabled, limit=$_dailyLimit');
    } catch (e) {
      debugPrint('AIService Remote Config okuma hatası: $e');
      _modelName = _defaultModelName;
      _isAiEnabled = true;
      _dailyLimit = _defaultDailyLimit;
    }
  }

  /// Günlük limit durumunu test edilebilir saf fonksiyon olarak hesaplar.
  static ({int yeniSayi, bool limitAsildi}) kontrolEtVeSayaciHesapla({
    required String? kayitliTarih,
    required String bugunTarih,
    required int suankiSayi,
    required int limit,
  }) {
    int sayi = (kayitliTarih == bugunTarih) ? suankiSayi : 0;
    if (sayi >= limit) {
      return (yeniSayi: sayi, limitAsildi: true);
    }
    return (yeniSayi: sayi + 1, limitAsildi: false);
  }

  static String bugunTarihKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    return "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";
  }

  /// Günlük tarama limitini kontrol eder ve sayacı bir artırır.
  /// Limit aşılmışsa AIServiceException fırlatır.
  static Future<void> checkAndIncrementDailyLimit() async {
    final prefs = await SharedPreferences.getInstance();
    final bugun = bugunTarihKey();
    final kayitliTarih = prefs.getString('ai_tarama_tarihi');
    final suankiSayi = prefs.getInt('ai_tarama_sayisi') ?? 0;

    final sonuc = kontrolEtVeSayaciHesapla(
      kayitliTarih: kayitliTarih,
      bugunTarih: bugun,
      suankiSayi: suankiSayi,
      limit: _dailyLimit,
    );

    if (sonuc.limitAsildi) {
      throw AIServiceException('Bugünlük tarama hakkın doldu, yarın tekrar dene.');
    }

    await prefs.setString('ai_tarama_tarihi', bugun);
    await prefs.setInt('ai_tarama_sayisi', sonuc.yeniSayi);
  }

  /// AI tarafından döndürülen JSON yanıtını ayrıştırır ve doğrular.
  /// Birim testlerinde doğrudan test edilebilir.
  static List<String> parseAndValidateShiftJson(String rawText) {
    String cleaned = rawText.trim();
    if (cleaned.startsWith('```json')) {
      cleaned = cleaned.substring(7);
    } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }
    if (cleaned.endsWith('```')) {
      cleaned = cleaned.substring(0, cleaned.length - 3);
    }
    cleaned = cleaned.trim();

    if (cleaned.isEmpty) {
      throw AIServiceException('Çizelge okunamadı, daha net bir fotoğraf deneyin.');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(cleaned);
    } catch (_) {
      throw AIServiceException('Çizelge okunamadı, daha net bir fotoğraf deneyin.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw AIServiceException('Çizelge okunamadı, daha net bir fotoğraf deneyin.');
    }

    final status = decoded['status']?.toString();
    if (status == 'belirsiz_kisi') {
      throw AmbiguousPersonException();
    }
    if (status == 'okunamadi' || status != 'ok') {
      throw AIServiceException('Çizelge okunamadı, daha net bir fotoğraf deneyin.');
    }

    final gunlerRaw = decoded['gunler'];
    if (gunlerRaw is! List || gunlerRaw.isEmpty || gunlerRaw.length > 62) {
      throw AIServiceException('Çizelge okunamadı, daha net bir fotoğraf deneyin.');
    }

    const validTypes = {'Gündüz', 'Akşam', 'Gece', 'Tatil'};
    final timeRegex = RegExp(r'^\d{2}:\d{2}-\d{2}:\d{2}$');
    final List<String> result = [];

    for (final item in gunlerRaw) {
      if (item is! Map) {
        throw AIServiceException('Çizelge okunamadı, daha net bir fotoğraf deneyin.');
      }
      final tur = item['tur']?.toString().trim() ?? '';
      final saat = item['saat']?.toString().trim() ?? '';

      if (!validTypes.contains(tur)) {
        throw AIServiceException('Çizelgede geçersiz vardiya türü tespit edildi.');
      }

      if (tur == 'Tatil') {
        if (saat.isNotEmpty && !timeRegex.hasMatch(saat)) {
          throw AIServiceException('Çizelgedeki çalışma saatleri anlaşılamadı.');
        }
        result.add('Tatil');
      } else {
        if (saat.isNotEmpty) {
          if (!timeRegex.hasMatch(saat)) {
            throw AIServiceException('Çizelgedeki çalışma saatleri anlaşılamadı.');
          }
          result.add('$tur|$saat');
        } else {
          result.add(tur);
        }
      }
    }

    if (result.isEmpty) {
      throw AIServiceException('Çizelge okunamadı, daha net bir fotoğraf deneyin.');
    }

    return result;
  }

  /// Belirtilen kaynaktan çizelge fotoğrafı seçer. Kullanıcı vazgeçerse null döner.
  static Future<XFile?> pickScheduleImage(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    return await picker.pickImage(
      source: source,
      maxWidth: 2048,
      imageQuality: 85,
    );
  }

  /// Seçilen fotoğrafı analiz eder ve vardiya döngüsünü çıkarır.
  static Future<List<String>> extractShiftFromXFile(
    XFile image, {
    String? kisiAdi,
  }) async {
    if (!isAvailable) {
      debugPrint('AIService: ai_enabled=false olduğu için işlem durduruldu.');
      throw AIServiceException('Yapay zeka servisi şu an kullanılamıyor.');
    }

    await checkAndIncrementDailyLimit();

    try {
      final Uint8List imageBytes = await image.readAsBytes();
      final mimeType = image.path.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';

      final String trimmedKisi = kisiAdi?.trim() ?? '';
      final String kisiTalimati = trimmedKisi.isNotEmpty
          ? "- Çizelgede '$trimmedKisi' isimli kişinin/satırın çalışma planını tespit et. SADECE bu kişinin satırını oku.\n"
          : "- Çizelgede tek bir kişinin çalışma planı varsa onu oku. Eğer çizelgede birden fazla kişi/satır varsa ve hangisinin istendiği belirsizse tahmin yürütme; status alanını 'belirsiz_kisi' olarak dön ve gunler listesini boş bırak ([]).\n";

      final String promptText =
          "Sen uzman bir insan kaynakları asistanısın. Bu fotoğraf bir çalışma/vardiya çizelgesidir.\n"
          "Görevlerin:\n"
          "$kisiTalimati"
          "- Çizelge okunamıyorsa, metinler seçilemiyorsa, bulanıksa veya bir vardiya/çalışma planı içermiyorsa asla uydurma yapma; status alanını 'okunamadi' olarak dön ve gunler listesini boş bırak ([]).\n"
          "- Vardiya türleri:\n"
          "  * Gündüz vardiyası için tur: 'Gündüz'\n"
          "  * Akşam vardiyası için tur: 'Akşam'\n"
          "  * Gece vardiyası için tur: 'Gece'\n"
          "  * İzin, tatil, istirahat, off günleri için tur: 'Tatil'\n"
          "- Çalışma saatleri:\n"
          "  * Eğer o güne ait başlangıç ve bitiş çalışma saati varsa saat alanına kesinlikle 'HH:mm-HH:mm' formatında (örn: '08:00-16:00', '16:00-00:00', '00:00-08:00', '08:00-20:00') yaz.\n"
          "  * Tatil günlerinde veya saat bilgisi bulunmayan günlerde saat alanını boş metin (\"\") olarak bırak.\n"
          "- Çıktıyı kesinlikle verilen JSON şemasına uygun olarak üret.";

      final generationConfig = GenerationConfig(
        temperature: 0,
        responseMimeType: 'application/json',
        responseSchema: Schema.object(
          properties: {
            'status': Schema.enumString(
              enumValues: ['ok', 'okunamadi', 'belirsiz_kisi'],
            ),
            'gunler': Schema.array(
              items: Schema.object(
                properties: {
                  'tur': Schema.enumString(
                    enumValues: ['Gündüz', 'Akşam', 'Gece', 'Tatil'],
                  ),
                  'saat': Schema.string(),
                },
              ),
            ),
          },
        ),
      );

      final model = _backend.generativeModel(
        model: _modelName,
        generationConfig: generationConfig,
      );
      final content = Content.multi([
        TextPart(promptText),
        InlineDataPart(mimeType, imageBytes),
      ]);

      final response = await model
          .generateContent([content])
          .timeout(const Duration(seconds: 30));

      final aiYaniti = response.text?.trim() ?? '';
      return parseAndValidateShiftJson(aiYaniti);
    } on TimeoutException catch (e) {
      debugPrint('AIService Zaman Aşımı Hatası: $e');
      throw AIServiceException('İstek zaman aşımına uğradı, internet bağlantınızı kontrol edin.');
    } on AIServiceException {
      rethrow;
    } on FirebaseAIException catch (e) {
      debugPrint('AIService FirebaseAIException: ${e.message} (code: ${e.toString()})');
      final errString = e.toString().toLowerCase();
      if (errString.contains('quota') || errString.contains('resource_exhausted') || errString.contains('429')) {
        throw AIServiceException('Servis şu an çok yoğun, lütfen biraz bekleyip tekrar deneyin.');
      }
      if (errString.contains('network') || errString.contains('socket') || errString.contains('connection')) {
        throw AIServiceException('İnternet bağlantınızı kontrol edin.');
      }
      if (errString.contains('agent platform') || errString.contains('aiplatform') || errString.contains('has not been used')) {
        throw AIServiceException('Yapay zeka servisi etkinleştirilmemiş (Google Cloud konsolundan Vertex AI / Agent Platform API açılmalıdır).');
      }
      throw AIServiceException('Servis şu an yanıt vermiyor, sonra tekrar deneyin.');
    } catch (e, st) {
      debugPrint('AIService Beklenmeyen Hata: $e\n$st');
      final errString = e.toString().toLowerCase();
      if (errString.contains('socket') || errString.contains('network') || errString.contains('clientexception')) {
        throw AIServiceException('İnternet bağlantınızı kontrol edin.');
      }
      if (errString.contains('quota') || errString.contains('429')) {
        throw AIServiceException('Servis şu an çok yoğun, lütfen biraz bekleyip tekrar deneyin.');
      }
      throw AIServiceException('Çizelge anlaşılamadı, daha net bir fotoğraf deneyin.');
    }
  }

  /// Geriye uyumluluk için fotoğraf seçip analiz eden tekil metod.
  static Future<List<String>?> extractShiftFromImage({
    String? kisiAdi,
    ImageSource source = ImageSource.gallery,
  }) async {
    final image = await pickScheduleImage(source);
    if (image == null) return null;
    return await extractShiftFromXFile(image, kisiAdi: kisiAdi);
  }
}
