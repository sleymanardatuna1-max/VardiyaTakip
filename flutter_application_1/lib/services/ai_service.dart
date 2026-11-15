import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class AIService {
  // TODO: Güvenlik için API anahtarını Firebase AI Logic (firebase_vertexai)
  // veya güvenli bir backend proxy üzerinden yönetin.
  // Derleme sırasında anahtar: flutter run/build --dart-define=GEMINI_API_KEY=YOUR_KEY
  static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');

  static Future<List<String>?> extractShiftFromImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return null;

    if (_apiKey.isEmpty) {
      throw Exception('Fotoğraf analiz edilemedi, daha net bir fotoğraf deneyin.');
    }

    try {
      final imageBytes = await File(image.path).readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final mimeType = image.path.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg';

      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent',
      );

      final response = await http.post(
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
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final candidates = data['candidates'] as List?;
        if (candidates == null || candidates.isEmpty) return [];

        final parts = candidates[0]['content']?['parts'] as List?;
        if (parts == null || parts.isEmpty) return [];

        String aiYaniti = parts[0]['text']?.toString().trim() ?? '';

        if (aiYaniti.contains("HATA") || aiYaniti.isEmpty) {
          return [];
        }

        List<String> cikarilanDongu = aiYaniti
            .split(',')
            .map((e) => e.trim().replaceAll("'", "").replaceAll('"', ''))
            .where((e) => e.isNotEmpty)
            .toList();
        return cikarilanDongu;
      } else {
        throw Exception('Fotoğraf analiz edilemedi, daha net bir fotoğraf deneyin.');
      }
    } catch (_) {
      throw Exception('Fotoğraf analiz edilemedi, daha net bir fotoğraf deneyin.');
    }
  }
}
