# Vardiya Takip

Vardiyalı çalışanlar (12/24, 12/36, 24/48, 2 Gündüz - 2 Gece - 2 Tatil ve özel döngüler) için geliştirilmiş modern, yerel öncelikli bir vardiya, nöbet ve ek mesai takip uygulamasıdır.

## Özellikler

- **Vardiya Hesaplayıcı:** 12/24, 12/36, 24/48, 2'li sistem ve kişiselleştirilmiş özel vardiya döngüleri desteği.
- **Yapay Zeka Destekli Çizelge Analizi:** Vardiya çizelgesi fotoğraflarından otomatik çalışma döngüsü tespiti (Firebase AI Logic / Gemini Flash).
- **Akıllı Bildirimler:** Vardiya başlangıç saatinden 2 saat önce otomatik hatırlatıcı bildirimler (çevrimdışı ve inexact alarm desteğiyle).
- **Ana Ekran Widget'ı (Android):** Günün vardiyasını anlık gösteren ve gece yarısı (00:05) otomatik güncellenen widget.
- **İstatistik ve Grafik:** Aylık çalışma saatleri, gündüz/akşam/gece/nöbet dağılımı ve ek mesai takibi.
- **Ek Kazanç / Maaş Hesabı:** Saatlik ücret ve mesai katsayısına göre aylık ek mesai kazanç hesaplayıcısı.
- **PDF Dışa Aktarma:** Seçilen ayın vardiya takvimini Türkçe karakter destekli olarak PDF formatında oluşturma ve paylaşma.
- **Gizlilik ve Güvenlik:** Tüm vardiya ve mesai verileri kullanıcının kendi cihazında yerel olarak saklanır.

## Firebase AI Logic Kurulumu

1. Firebase Console'da projenizi açın ve **Build > Firebase AI Logic (Vertex AI)** servisini etkinleştirin.
2. **App Check** menüsünden Android uygulamanız için **Play Integrity** (ve test için Debug token) kaydını yapın.
3. İsteğe bağlı olarak **Remote Config** üzerinden `gemini_model` (örn: `gemini-2.5-flash`) ve `ai_enabled` (`true`/`false`) parametrelerini yönetebilirsiniz.
4. İstemci tarafında hiçbir API anahtarı tutulmaz; kimlik doğrulama ve yetkilendirme Firebase altyapısı üzerinden güvenle sağlanır.
