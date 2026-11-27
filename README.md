# SnabbPDF: İsveç pazarı için PDF araç kutusu (iOS 17+, SwiftUI)

Dil: İngilizce, İsveççe, Türkçe (telefonun diline göre otomatik seçilir).
Tüm işlemler cihazda yapılır, sunucu yok. Bu, App Store'da ve İsveçli kullanıcıya karşı güçlü bir mesaj.

## Kurulum
```bash
brew install xcodegen
cd SnabbPDF
xcodegen generate
open SnabbPDF.xcodeproj
```
1. `project.yml` içinde `DEVELOPMENT_TEAM` ve `PRODUCT_BUNDLE_IDENTIFIER` değerlerini değiştir.
2. `StoreManager.swift` içindeki ürün ID'lerini App Store Connect'tekilerle aynı yap.
3. Simülatörde satın alma testi `Products.storekit` ile çalışır (scheme'e bağlı).
   Belge tarayıcı simülatörde çalışmaz, gerçek iPhone gerekir.
4. AppIcon için 1024×1024 bir PNG ekle.

## Özellikler → dosyalar
| Özellik | Dosya | Ücret |
|---|---|---|
| Belge tarama (VNDocumentCamera) | `ScannerView.swift` | Ücretsiz |
| Fotoğraftan PDF | `HomeView.swift` + `PDFService.pdfData` | Ücretsiz |
| PDF içe aktar / paylaş | `DocumentStore`, `DocumentView` | Ücretsiz |
| Sayfa sırala, sil, döndür, tek sayfa dışa aktar | `OrganizeView.swift` | Ücretsiz |
| PDF birleştir | `MergeView.swift` | Pro |
| Sıkıştırma (1/2/5 MB sınırına otomatik sığdırma) | `CompressView.swift` | Pro |
| İmza, metin, vurgulama | `EditorView.swift`, `SignaturePadView.swift` | Pro |
| PDF'ten JPG/PNG | `PDFService.exportImages` | Pro |

Her Pro aracı 2 kez ücretsiz denenebilir (`StoreManager.freeUsesPerFeature`).

## Fiyatlandırma (önerilen)
- **Livstid / Ömür boyu: 99 kr**, tek seferlik (non-consumable). Ana ürün olarak öne çıkarılıyor.
- **Månad / Aylık: 19 kr**, otomatik yenilenen abonelik. "Bir kere lazım oldu" diyen kullanıcı için.

Kabaca net gelir (fiyata %25 moms dahil, Apple Small Business Program ile %15 komisyon):
| Fiyat | Moms hariç | Sana kalan |
|---|---|---|
| 5,90 kr | 4,72 | ~4,0 kr |
| 9,90 kr | 7,92 | ~6,7 kr |
| 19 kr | 15,20 | ~12,9 kr |
| 99 kr | 79,20 | ~67,3 kr |

## Notlar ve bilinen sınırlar
- Sıkıştırma sayfaları JPEG'e çevirir. Taranmış belgelerde boyut çok düşer, ama yalnızca metin içeren PDF'lerde metin seçilemez hale gelir. Dosya küçülmüyorsa uygulama bunu söyler ve kaydetmez.
- İmza ve metin sayfaya gömülür ("flatten"); orijinal dosya korunur, yeni kopya "(signed)" adıyla kaydedilir.
- Ücretsiz kullanım sayacı UserDefaults'ta tutulur; uygulama silinip yeniden kurulursa sıfırlanır. İstersen Keychain'e taşı.
- Ödeme ekranındaki gizlilik politikası linki (`example.com/privacy`) yer tutucu; aboneliklerde Apple gerçek bir link ister.

## ASO anahtar kelimeleri (İsveççe)
skanna, skanner, pdf, komprimera pdf, minska pdf, signera, underskrift, slå ihop pdf, dokument, blankett, Försäkringskassan
