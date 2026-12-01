import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models.dart';
import '../services/ai_service.dart';
import '../services/shift_service.dart';
import '../services/analytics_service.dart';
import '../screens/shift_preview_screen.dart';
import '../theme.dart';

class ShiftExtractionHelper {
  /// Fotoğraftan vardiya çıkarma akışını baştan sona yönetir.
  /// HomeScreen ve SettingsScreen tarafından ortak kullanılır.
  static Future<void> baslat({
    required BuildContext context,
    required ShiftService shiftService,
    required VoidCallback onCompleted,
    void Function(bool loading)? onLoadingChanged,
    VoidCallback? onSettingsChanged,
  }) async {
    if (!AIService.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yapay zeka servisi şu an kullanılamıyor.')),
      );
      return;
    }

    final selection = await _kaynakVeKisiSecimiGoster(context);
    if (selection == null) return;

    final ImageSource source = selection.source;
    String? currentKisiAdi = selection.kisiAdi;

    final XFile? image = await AIService.pickScheduleImage(source);
    if (image == null) return;

    onLoadingChanged?.call(true);
    await AnalyticsService.logFotoTaramaBasladi();

    try {
      late final List<String> cikarilanDongu;

      while (true) {
        try {
          cikarilanDongu = await AIService.extractShiftFromXFile(
            image,
            kisiAdi: currentKisiAdi,
          );
          await AnalyticsService.logFotoTaramaBasarili();
          break; // Başarılı
        } on AmbiguousPersonException catch (_) {
          if (!context.mounted) return;
          onLoadingChanged?.call(false);
          final String? yeniKisi = await _kisiAdiSorDiyalogu(context, currentKisiAdi);
          if (!context.mounted) return;

          if (yeniKisi != null && yeniKisi.trim().isNotEmpty) {
            currentKisiAdi = yeniKisi.trim();
            onLoadingChanged?.call(true);
            continue; // Yeni kişi adıyla tekrar dene
          } else {
            return; // Kullanıcı iptal etti
          }
        }
      }

      if (!context.mounted) return;
      if (cikarilanDongu.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fotoğraf analiz edilemedi, daha net bir fotoğraf deneyin.')),
        );
        return;
      }

      onLoadingChanged?.call(false);

      // --- ÖNİZLEME VE DÜZENLEME EKRANI ---
      final List<String>? onaylananDongu = await Navigator.push<List<String>>(
        context,
        MaterialPageRoute(
          builder: (ctx) => ShiftPreviewScreen(initialCycle: cikarilanDongu),
        ),
      );

      if (!context.mounted) return;
      if (onaylananDongu == null || onaylananDongu.isEmpty) {
        return; // Kullanıcı önizlemeden vazgeçti
      }

      onLoadingChanged?.call(true);

      // --- 20+ GÜN TEKRAR KONTROLÜ ---
      bool donguTekrarEtsin = true;
      if (onaylananDongu.length >= 20) {
        final bool? tekrar = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppTheme.cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Çizelge Tekrarı', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            content: const Text(
              'Bu bir aylık çizelge mi? Tekrar etsin mi?',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Tekrar Etmesin', style: TextStyle(color: AppTheme.textGray)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.black),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Tekrar Etsin', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
        donguTekrarEtsin = tekrar ?? true;
      }

      if (!context.mounted) return;

      // --- BAŞLANGIÇ TARİHİ SEÇİMİ ---
      final DateTime? secilenTarih = await showDatePicker(
        context: context,
        initialDate: DateTime.now(),
        firstDate: DateTime(2023),
        lastDate: DateTime(2040),
        helpText: 'VARDIYANIN BAŞLADIĞI İLK GÜNÜ SEÇİN',
        cancelText: 'İPTAL',
        confirmText: 'TAKVİME UYGULA',
      );

      if (!context.mounted) return;
      if (secilenTarih == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tarih seçilmediği için işlem iptal edildi.')),
        );
        return;
      }

      // --- AYARLARI KAYDET VE GÜNCELLE ---
      await shiftService.saveSettings(
        secilenTarih,
        VardiyaSistemi.ozelDuzen,
        onaylananDongu,
        donguTekrarEtsin: donguTekrarEtsin,
      );
      await shiftService.bildirimIzniniIste();
      onSettingsChanged?.call();
      shiftService.widgetGuncelle();
      shiftService.gelecekBildirimleriKur();

      onCompleted();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Takvim fotoğraftan başarıyla oluşturuldu!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on AIServiceException catch (e) {
      await AnalyticsService.logFotoTaramaHata('ai_servis_hatasi');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e, st) {
      await AnalyticsService.logFotoTaramaHata('genel_hata');
      debugPrint('ShiftExtractionHelper Hatası: $e\n$st');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fotoğraf analiz edilemedi, daha net bir fotoğraf deneyin.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      onLoadingChanged?.call(false);
    }
  }

  /// Fotoğraf kaynağından önce kişi adı ve kamera/galeri seçimi yaptıran bottom sheet.
  static Future<_ExtractionPromptResult?> _kaynakVeKisiSecimiGoster(BuildContext context) async {
    final TextEditingController kisiController = TextEditingController();

    final result = await showModalBottomSheet<_ExtractionPromptResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Tutamaç
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                'Çizelge Fotoğrafından Vardiya Çıkar',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),

              // Gizlilik bilgilendirme kutusu
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.shield_outlined, color: AppTheme.primaryColor, size: 18),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Fotoğrafınız, çalışma saatlerinizin çıkarılması amacıyla Firebase AI Logic (Gemini) servisine iletilir.',
                        style: TextStyle(fontSize: 12, color: Colors.white70, height: 1.3),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Kişi Adı Giriş Alanı
              TextField(
                controller: kisiController,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Çizelgede adın veya satırın (boş bırakabilirsin)',
                  labelStyle: const TextStyle(color: AppTheme.textGray, fontSize: 13),
                  hintText: 'Örn: Ahmet Yılmaz veya Satır 4',
                  hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
                  prefixIcon: const Icon(Icons.person_outline_rounded, color: AppTheme.primaryColor),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.04),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppTheme.primaryColor),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Kamera ve Galeri Seçim Butonları
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.camera_alt_rounded),
                      label: const Text('Kamera', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () {
                        Navigator.pop(
                          ctx,
                          _ExtractionPromptResult(
                            source: ImageSource.camera,
                            kisiAdi: kisiController.text.trim().isEmpty ? null : kisiController.text.trim(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.photo_library_rounded, color: AppTheme.primaryColor),
                      label: const Text('Galeri', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () {
                        Navigator.pop(
                          ctx,
                          _ExtractionPromptResult(
                            source: ImageSource.gallery,
                            kisiAdi: kisiController.text.trim().isEmpty ? null : kisiController.text.trim(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      kisiController.dispose();
    });
    return result;
  }

  /// "belirsiz_kisi" hatası alındığında kişiye adını soran yönlendirici diyalog.
  static Future<String?> _kisiAdiSorDiyalogu(BuildContext context, String? previous) async {
    final TextEditingController tc = TextEditingController(text: previous ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Kişi Adı Belirtin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Çizelgede birden fazla kişi tespit edildi. Lütfen çizelgedeki adınızı veya satır numaranızı yazın:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: tc,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'Örn: Ahmet Yılmaz veya 3. Satır',
                hintStyle: TextStyle(color: Colors.white24),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppTheme.primaryColor)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('İptal', style: TextStyle(color: AppTheme.textGray)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, tc.text.trim()),
            child: const Text('Tekrar Dene', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      tc.dispose();
    });
    return result;
  }
}

class _ExtractionPromptResult {
  final ImageSource source;
  final String? kisiAdi;

  _ExtractionPromptResult({required this.source, this.kisiAdi});
}
