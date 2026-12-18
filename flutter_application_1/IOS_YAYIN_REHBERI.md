# Vardiya Takip: App Store Yayın Rehberi

iOS projesi App Store'a hazırlandı. Ancak **iOS derlemesi yalnızca macOS + Xcode ile yapılabilir**, bu yüzden son adımlar bir Mac'te (ya da Codemagic gibi bir bulut Mac'te) yapılmalı.

## Kodda yapılan iOS düzenlemeleri

| Konu | Ne yapıldı |
|---|---|
| **Apple ile Giriş** | App Store kuralı 4.8 gereği eklendi: giriş ekranı, Ayarlar ve ana sayfadaki "hesabını bağla" kartı. Kod: `lib/services/apple_auth.dart` |
| **Hesap silme** | Apple kullanıcısında, silmeden önce Apple jetonları iptal ediliyor (Apple şartı). |
| **Google ile Giriş (iOS)** | `Info.plist` dosyasına `GIDClientID` ve ters URL şeması eklendi. `getGoogleSignIn()` iOS istemci kimliğini kullanıyor. |
| **App Check** | iOS için DeviceCheck sağlayıcısı (debug'da Debug sağlayıcısı). |
| **Ana ekran widget'ı** | Yalnızca Android'de var. iOS'ta çağrılar atlanıyor, uygulama çökmüyor. |
| **Bildirim ayarı butonu** | iOS'ta uygulamanın Ayarlar sayfasını açıyor. |
| **Ön plan bildirimleri** | `AppDelegate.swift`: uygulama açıkken de hatırlatıcılar görünüyor. |
| **Minimum iOS** | 15.0 (Firebase'in güncel sürümü bunu istiyor). `Podfile` eklendi. |
| **Cihaz** | Yalnızca iPhone, dikey ekran. iPad ekran görüntüsü gerekmez. |
| **Gizlilik bildirimi** | `ios/Runner/PrivacyInfo.xcprivacy` (Apple 2024 zorunluluğu). |
| **Şifreleme beyanı** | `ITSAppUsesNonExemptEncryption = false`. Her yüklemede soru sorulmaz. |
| **Uygulama simgesi** | Siyah çerçevesiz iOS simgesi: `assets/logo_ios.png`. Tüm boyutlar yenilendi. |
| **Galeriye kaydetme izni** | PDF paylaşımında "Görüntüyü Kaydet" seçilirse çökmesin diye açıklama eklendi. |

## 1. Hesaplar ve konsol ayarları (Mac gerekmez)

1. **Apple Developer Program** üyeliği: yıllık 99 $, https://developer.apple.com/programs/
2. **Firebase Console → Authentication → Sign-in method → Apple → Etkinleştir.**
   iOS için ek bir anahtar gerekmez.
3. **Firebase Console → App Check → iOS uygulaması (com.multistech.vardiyatakip) → DeviceCheck → Kaydet.**
   - Apple Developer → Certificates, IDs & Profiles → **Keys → "+" → DeviceCheck** işaretle → `.p8` dosyasını indir.
   - Firebase'e Key ID, Team ID ve `.p8` dosyasını yükle.
   - Bu yapılmazsa ve App Check zorunluysa **yapay zekâ ile çizelge tarama iOS'ta çalışmaz.**
4. **Gizlilik politikası sayfasını güncelle:**
   - "Apple ile Giriş" ile ad ve e-posta alındığını,
   - çizelge fotoğrafının yapay zekâ analizi için Google'a (Firebase AI / Gemini) gönderildiğini,
   - Firebase Analytics ve Crashlytics kullanıldığını yaz.

## 2. Mac'te derleme

```bash
git pull
cd flutter_application_1
flutter pub get
cd ios && pod install && cd ..
open ios/Runner.xcworkspace
```

Xcode'da:
1. **Runner → Signing & Capabilities**
   - Team: kendi Apple Developer hesabını seç.
   - "Automatically manage signing" açık kalsın.
2. Listede **"Sign in with Apple"** yetkisi görünmeli; `Runner.entitlements` dosyasından otomatik gelir. Görünmüyorsa "+ Capability → Sign in with Apple" ile ekle.
3. Gerçek bir iPhone'da çalıştırıp şunları dene:
   - Apple ile giriş ve Google ile giriş
   - Misafir girişi ("Hemen Başla")
   - Bildirim izni ve hatırlatıcı
   - Çizelge fotoğrafı tarama
   - PDF paylaşma
   - Hesap silme

Mağaza paketi:

```bash
flutter build ipa --release
```

Çıkan `build/ios/ipa/*.ipa` dosyasını **Transporter** uygulamasıyla ya da Xcode → Organizer → Distribute App ile App Store Connect'e yükle.

> Mac'in yoksa: **Codemagic** (codemagic.io) Windows'tan bulutta iOS derlemesi yapıp App Store Connect'e yükleyebilir. İmzalama için App Store Connect API anahtarı gerekir.

## 3. App Store Connect

- **Uygulama adı:** Vardiya Takip (alınmışsa "Vardiya Takip: Nöbet Takvimi" gibi)
- **Paket kimliği:** com.multistech.vardiyatakip
- **Kategori:** Verimlilik (yan kategori: İş)
- **Yaş sınırı:** 4+
- **Gizlilik politikası URL'si:** https://sleymanardatuna1-max.github.io/VardiyaTakip/privacy.html
- **Ekran görüntüleri:** 6.9" iPhone (1320 × 2868) zorunlu.
  - Simülatörde "iPhone 16 Pro Max" ile çekilebilir.
  - Reklam videolarındaki ekranlar da örnek olarak kullanılabilir.
- **Uygulama önizleme videosu (isteğe bağlı):** `reklam/out` altındaki uygulama tanıtım videoları. 15–30 sn olmalı ve **yalnızca uygulama ekranı** içermeli. Oyunculu sahneler önizleme videosunda kabul edilmez.

### App Privacy (Uygulama Gizliliği) cevapları

`PrivacyInfo.xcprivacy` ile aynı olmalı:

| Veri | Kimliğe bağlı mı | Amaç |
|---|---|---|
| Kullanıcı Kimliği | Evet | Uygulama İşlevselliği |
| E-posta Adresi | Evet | Uygulama İşlevselliği |
| Ad | Evet | Uygulama İşlevselliği |
| Çökme Verileri | Hayır | Uygulama İşlevselliği |
| Ürün Etkileşimi | Hayır | Analiz |
| Aygıt Kimliği | Hayır | Analiz |
| Fotoğraflar | Hayır | Uygulama İşlevselliği |

Fotoğraflar: Yalnızca yapay zekâ analizi için gönderilir, saklanmaz. Apple'ın tanımına göre "toplanmıyor" da denebilir; emin değilsen beyan et.

**İzleme (Tracking):** Hayır.

### İnceleme notu (Review Notes) önerisi

> Giriş gerekmez: açılışta "Hemen Başla" ile misafir olarak kullanılabilir. İsteğe bağlı olarak Apple veya Google ile giriş yapılabilir. Hesap silme: Ayarlar → Hesabı Sil. Çizelge fotoğrafı tarama özelliği, fotoğrafı yalnızca vardiyaları okumak için Firebase AI'ya gönderir. Ana ekran widget'ı şu an yalnızca Android'de bulunur.

## Bilinen sınırlamalar

- **iOS ana ekran widget'ı yok.** Android'deki widget yerel Kotlin koduyla yazıldı. iOS için ayrı bir WidgetKit eklentisi (Swift) gerekir; ayrı bir iş olarak yapılabilir.
- **iPad desteklenmiyor** (yalnızca iPhone).
- Bu değişiklikler Windows'ta `flutter analyze` ve `flutter test` ile doğrulandı. **iOS derlemesi ve gerçek cihaz testi henüz yapılmadı.**
