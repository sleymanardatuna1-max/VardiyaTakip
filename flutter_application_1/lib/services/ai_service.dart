import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class AIServiceException implements Exception {
  final String message;
  AIServiceException(this.message);

  @override
  String toString() => message;
}

class AIService {
  // Model adı tek bir sabit olarak tutuluyor.
  static const String _modelName = 'gemini-2.5-flash';

  // TODO: Güvenlik için API anahtarını Firebase AI Logic (firebase_vertexai)
  // veya güvenli bir backend proxy üzerinden yönetin.
  // Derleme sırasında anahtar: flutter run/build --dart-define=GEMINI_API_KEY=YOUR_KEY
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');

  /// API anahtarının tanımlı olup olmadığını döndürür.
  static bool get isAvailable => _apiKey.isNotEmpty;

  static Future<List<String>?> extractShiftFromImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return null;

    if (!isAvailable) {
      debugPrint('AIService: GEMINI_API_KEY dart-define olarak tanımlanmamış.');
      throw AIServiceException('Yapay zeka servisi şu an kullanılamıyor.');
    }

    try {
      final imageBytes = await File(image.path).readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final mimeType = image.path.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';

      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$_modelName:generateContent',
      );

      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': _apiKey,
            },
            body: jsonEncode({
              "contents": [
                {
                  "parts": [
                    {
                      "text":
                          "Sen uzman bir insan kaynakları asistanısın. Bu fotoğraf bir vardiya çizelgesidir.\n"
                          "1. Tablodaki en belirgin veya işaretlenmiş kişinin çalışma döngüsünü tespit et.\n"
                          "2. Yazılı olan çalışma saatlerini analiz et.\n"
                          "3. Eğer gün Gündüz vardiyası ise ve saat varsa: 'Gündüz|08:00-16:00' formatında yaz. Saat yoksa sadece 'Gündüz' yaz.\n"
                          "4. Eğer gün Akşam veya Gece ise ve saat varsa: 'Gece|16:00-00:00' veya 'Gece|00:00-08:00' formatında yaz. Saat yoksa sadece 'Gece' yaz.\n"
                          "5. Eğer gün tatil, off veya izin ise sadece 'Tatil' yaz.\n"
                          "Bana SADECE elde ettiğin bu döngüyü aralarında virgül olacak şekilde liste halinde ver. Başka hiçbir açıklama ekleme.\n"
                          "Örnek Çıktı: Gündüz|08:00-16:00, Gündüz|08:00-16:00, Gece|16:00-00:00, Gece|16:00-00:00, Tatil, Tatil",
                    },
                    {
                      "inline_data": {"mime_type": mimeType, "data": base64Image},
                    },
                  ],
                },
              ],
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        try {
          final data = jsonDecode(response.body);
          final candidates = data['candidates'] as List?;
          if (candidates == null || candidates.isEmpty) {
            throw AIServiceException('Çizelge anlaşılamadı, daha net bir fotoğraf deneyin.');
          }

          final parts = candidates[0]['content']?['parts'] as List?;
          if (parts == null || parts.isEmpty) {
            throw AIServiceException('Çizelge anlaşılamadı, daha net bir fotoğraf deneyin.');
          }

          String aiYaniti = parts[0]['text']?.toString().trim() ?? '';

          if (aiYaniti.contains("HATA") || aiYaniti.isEmpty) {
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
        } catch (e) {
          if (e is AIServiceException) rethrow;
          debugPrint('AIService JSON/Ayrıştırma Hatası: $e');
          throw AIServiceException('Çizelge anlaşılamadı, daha net bir fotoğraf deneyin.');
        }
      } else if (response.statusCode == 429) {
        debugPrint('AIService 429 Hatası: ${response.body}');
        throw AIServiceException('Servis şu an çok yoğun, lütfen biraz bekleyip tekrar deneyin.');
      } else if (response.statusCode == 404 || response.statusCode >= 500) {
        debugPrint('AIService HTTP ${response.statusCode} Hatası: ${response.body}');
        throw AIServiceException('Servis şu an yanıt vermiyor, sonra tekrar deneyin.');
      } else {
        debugPrint('AIService HTTP ${response.statusCode} Hatası: ${response.body}');
        throw AIServiceException('Servis şu an yanıt vermiyor, sonra tekrar deneyin.');
      }
    } on TimeoutException catch (e) {
      debugPrint('AIService Zaman Aşımı Hatası: $e');
      throw AIServiceException('İstek zaman aşımına uğradı, internet bağlantınızı kontrol edin.');
    } on SocketException catch (e) {
      debugPrint('AIService Ağ Hatası (SocketException): $e');
      throw AIServiceException('İnternet bağlantınızı kontrol edin.');
    } on http.ClientException catch (e) {
      debugPrint('AIService Ağ Hatası (ClientException): $e');
      throw AIServiceException('İnternet bağlantınızı kontrol edin.');
    } on AIServiceException {
      rethrow;
    } catch (e, st) {
      debugPrint('AIService Beklenmeyen Hata: $e\n$st');
      throw AIServiceException('Çizelge anlaşılamadı, daha net bir fotoğraf deneyin.');
    }
  }
}
