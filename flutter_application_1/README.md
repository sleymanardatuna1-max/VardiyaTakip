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
- **Gizlilik ve Güvenlik:** Tüm vardiya ve mesai verileri kullanıcının kendi cihazında yerel olarak saklanır (isteğe bağlı çizelge analizi sırasında seçilen fotoğraf yalnızca döngü tespiti amacıyla Google Gemini modeline iletilir ve sunucularda saklanmaz).

## Firebase ve App Check Yapılandırması

1. **SHA Parmak İzleri:**
   - Firebase Console > Proje Ayarları > Genel bölümünden Android uygulamanıza ait `SHA-1` ve `SHA-256` parmak izlerini ekleyin.
   - Bu parmak izleri hem Google ile Giriş yapabilmek hem de App Check (Play Integrity) doğrulaması için zorunludur.

2. **App Check:**
   - **Play Integrity (Release):** Firebase Console > App Check altından Android uygulamanızı kaydedin ve Google Play Console ile bağlayın.
   - **Debug Provider (Geliştirme / Test):** Emülatör veya test cihazında çalışırken konsolda loglanan App Check Debug Token'ı Firebase Console > App Check > Uygulamalar > Manage Debug Tokens ekranına kaydedin.

3. **Remote Config Parametreleri:**
   Firebase Console > Remote Config üzerinden aşağıdaki parametreler yönetilebilir:
   - `gemini_model` (String, varsayılan: `gemini-2.5-flash`): Analiz için kullanılan Gemini model adı.
   - `ai_enabled` (Boolean, varsayılan: `true`): Yapay zeka ile çizelge analizi özelliğinin uygulama güncellemesi gerekmeden açılıp kapatılmasını sağlar.
   - `ai_backend` (String, varsayılan: `google`): Firebase AI arka yüz seçimi (`google` -> `FirebaseAI.googleAI()`, `agent` -> `FirebaseAI.agentPlatform()`).

4. **API Anahtarı Güvenliği:**
   İstemci tarafında hiçbir yapay zeka veya servis API anahtarı barındırılmaz; kimlik doğrulama, yetkilendirme ve model erişimi Firebase altyapısı (Firebase AI Logic & App Check) üzerinden güvenle yürütülür.

## Derleme ve Dağıtım (Build & Release)

### 1. İmzalama Yapılandırması (`android/key.properties`)
Uygulamayı imzalamak için `flutter_application_1/android/key.properties` dosyasını oluşturun. **Bu dosya ve keystore dosyaları kesinlikle versiyon kontrolüne (Git) eklenmemelidir (`.gitignore` dosyasındadır).**

Örnek `key.properties` şablonu:
```properties
storePassword=KEYSTORE_PAROLASI
keyPassword=ANAHTAR_PAROLASI
keyAlias=ANAHTAR_TAKMA_ADI
storeFile=/dosya/yolu/upload-keystore.jks
```

### 2. Sürüm Kodu Artırımı (`pubspec.yaml`)
Google Play Console, her yeni yüklemede önceki yüklemelerden daha büyük bir sürüm kodu bekler:
- `pubspec.yaml` içerisindeki `version: 1.0.0+1` ifadesindeki `+1` derleme numarasıdır (build number / versionCode).
- Her yeni Play Store sürümünde bu sayıyı artırın (örneğin: `version: 1.0.0+2`, `version: 1.0.1+3`).

### 3. Release App Bundle Derleme
Google Play'e yüklenecek `.aab` dosyasını derlemek için:
```bash
flutter build appbundle --release
```
- Bu komut R8 kod küçültme (`isMinifyEnabled = true`) ve kaynak küçültme (`isShrinkResources = true`) işlemlerini otomatik olarak uygular.
- Çıktı dosyası: `build/app/outputs/bundle/release/app-release.aab`
