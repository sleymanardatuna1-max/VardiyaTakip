import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:image_picker/image_picker.dart';

class AIServiceException implements Exception {
  final String message;
  AIServiceException(this.message);

  @override
  String toString() => message;
}

class AIService {
  static const String _defaultModelName = 'gemini-2.5-flash';
  static String _modelName = _defaultModelName;
  static bool _isAiEnabled = true;
  static String _backendType = 'google';

  /// Remote Config'ten gelen değere göre özelliğin aktif olup olmadığını senkron döndürür.
  static bool get isAvailable => _isAiEnabled;

  /// Backend seçimi Remote Config'teki ai_backend parametresine göre yönetilir ("google" -> googleAI, "agent" -> agentPlatform).
  static FirebaseAI get _backend {
    if (_backendType == 'agent') {
      return FirebaseAI.agentPlatform();
    }
    return FirebaseAI.googleAI();
  }

  /// main() içinde Remote Config yüklendikten sonra senkron okuma için değişkenleri günceller.
  static void setupFromRemoteConfig(FirebaseRemoteConfig remoteConfig) {
    try {
      final configModel = remoteConfig.getString('gemini_model').trim();
      _modelName = configModel.isNotEmpty ? configModel : _defaultModelName;
      _isAiEnabled = remoteConfig.getBool('ai_enabled');
      final configBackend = remoteConfig.getString('ai_backend').trim().toLowerCase();
      _backendType = configBackend.isNotEmpty ? configBackend : 'google';
      debugPrint('AIService Remote Config: model=$_modelName, ai_enabled=$_isAiEnabled, ai_backend=$_backendType');
    } catch (e) {
      debugPrint('AIService Remote Config okuma hatası: $e');
      _modelName = _defaultModelName;
      _isAiEnabled = true;
      _backendType = 'google';
    }
  }

  static Future<List<String>?> extractShiftFromImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (image == null) return null;

    if (!isAvailable) {
      debugPrint('AIService: ai_enabled=false olduğu için işlem durduruldu.');
      throw AIServiceException('Yapay zeka servisi şu an kullanılamıyor.');
    }

    try {
      final Uint8List imageBytes = await image.readAsBytes();
      final mimeType = image.path.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';

      const String promptText =
          "Sen uzman bir insan kaynakları asistanısın. Bu fotoğraf bir vardiya çizelgesidir.\n"
          "1. Tablodaki en belirgin veya işaretlenmiş kişinin çalışma döngüsünü tespit et.\n"
          "2. Yazılı olan çalışma saatlerini analiz et.\n"
          "3. Eğer gün Gündüz vardiyası ise ve saat varsa: 'Gündüz|08:00-16:00' formatında yaz. Saat yoksa sadece 'Gündüz' yaz.\n"
          "4. Eğer gün Akşam veya Gece ise ve saat varsa: 'Gece|16:00-00:00' veya 'Gece|00:00-08:00' formatında yaz. Saat yoksa sadece 'Gece' yaz.\n"
          "5. Eğer gün tatil, off veya izin ise sadece 'Tatil' yaz.\n"
          "Bana SADECE elde ettiğin bu döngüyü aralarında virgül olacak şekilde liste halinde ver. Başka hiçbir açıklama ekleme.\n"
          "Örnek Çıktı: Gündüz|08:00-16:00, Gündüz|08:00-16:00, Gece|16:00-00:00, Gece|16:00-00:00, Tatil, Tatil";

      final model = _backend.generativeModel(model: _modelName);
      final content = Content.multi([
        TextPart(promptText),
        InlineDataPart(mimeType, imageBytes),
      ]);

      final response = await model
          .generateContent([content])
          .timeout(const Duration(seconds: 30));

      final aiYaniti = response.text?.trim() ?? '';

      if (aiYaniti.isEmpty || aiYaniti.contains("HATA")) {
        throw AIServiceException('Çizelge anlaşılamadı, daha net bir fotoğraf deneyin.');
      }

      List<String> cikarilanDongu = aiYaniti
          .split(',')
          .map((e) => e.trim().replaceAll("'", "").replaceAll('"', ''))
          .where((e) => e.isNotEmpty)
          .toList();

      if (cikarilanDongu.isEmpty) {
        throw AIServiceException('Çizelge anlaşılamadı, daha net bir fotoğraf deneyin.');
      }

      return cikarilanDongu;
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
}
