# SnabbPDF – devir notu (yeni Claude oturumu için)

Merhaba Claude. Önceki bir oturumda seninle İsveç pazarı için bir iOS PDF uygulaması yazdık. Kod ekteki SnabbPDF.zip dosyasında (ya da bağlı klasörümde). Kaldığımız yerden devam et. Benimle Türkçe konuş.

## Hedef
İsveç pazarı için hızlı, sade bir iPhone PDF araç kutusu. Arayüz İngilizce, İsveççe ve Türkçe. Her şey cihazda çalışıyor, sunucu yok ("Inget laddas upp" pazarlama mesajı).

## Teknik durum
- SwiftUI, iOS 17+, Swift 5 modu, sadece iPhone. Proje XcodeGen ile üretiliyor (`project.yml`): `brew install xcodegen && xcodegen generate`.
- Bundle ID: `se.example.snabbpdf` (yer tutucu). `DEVELOPMENT_TEAM` boş.
- Kod HİÇ DERLENMEDİ: önceki oturum Linux'taydı, Xcode yoktu. İlk iş: derle, hataları düzelt, simülatörde çalıştır, ekran görüntüleri al.

## Dosyalar
- `App/SnabbPDFApp.swift`: giriş noktası. DocumentStore ve StoreManager environmentObject olarak veriliyor.
- `Core/DocumentStore.swift`: PDF'ler Documents klasöründe (Files uygulamasında da görünür). Kaydetme, üzerine yazma, içe aktarma, silme.
- `Core/PDFService.swift`: tüm PDF işlemleri. Fotoğraftan PDF, birleştirme, sayfalardan PDF, sıkıştırma (JPEG'e rasterize ediyor; seviyeler low/medium/high/extreme; "X MB'ye sığdır" seviyeleri sırayla deniyor), flatten (imza/metin/vurgu sayfaya gömülür), PDF'ten JPG/PNG.
- `Store/StoreManager.swift`: StoreKit 2. `se.example.snabbpdf.pro.monthly` (abonelik) ve `se.example.snabbpdf.pro.lifetime` (non-consumable). Her Pro özelliği 2 kez ücretsiz deneniyor (UserDefaults).
- `Store/PaywallView.swift`: Livstid öne çıkan, "Bäst värde" etiketli. Gizlilik linki yer tutucu (example.com/privacy).
- `Views/HomeView.swift`: 4 araç kutusu (Tara, Fotoğraftan PDF, İçe aktar, Birleştir) + belge listesi.
- `Views/ScannerView.swift`: VNDocumentCameraViewController.
- `Views/DocumentView.swift`: PDF önizleme + alt bar (Sayfalar, İmzala, Sıkıştır, Görsele) + paylaş.
- `Views/OrganizeView.swift`: sürükle-bırak sıralama, silme, döndürme, tek sayfa dışa aktarma. Orijinalin üzerine yazar.
- `Views/MergeView.swift`: dokunma sırasıyla seçip birleştirme.
- `Views/CompressView.swift`: boyut sınırı (<1/2/5 MB, varsayılan 2 MB) ya da kalite seçimi. Sonuç "(compressed)" kopyası olarak kaydedilir. Küçülmüyorsa kaydetmez.
- `Views/EditorView.swift`: imza/metin/vurgu ekleme. Overlay'ler normalize koordinatlı; sürükle, köşeden boyutlandır, ✕ ile sil. "(signed)" kopyası olarak kaydeder.
- `Views/SignaturePadView.swift`: PencilKit ile imza. Son imza Application Support'ta saklanıyor (dark mode'da siyah kalması için light trait ile render).
- `Resources/{en,sv,tr}.lproj/Localizable.strings` + `InfoPlist.strings`: üç dilde de tüm anahtarlar mevcut.
- `Products.storekit`: yerel satın alma testi (scheme'e bağlı).

## Para kazanma kararı
- Ücretsiz: tarama, fotoğraftan PDF, içe aktarma, sayfa düzenleme, paylaşma.
- Pro: sıkıştırma, imza/metin/vurgu, birleştirme, PDF'ten görsel.
- Fiyat önerisi: Livstid 99 kr (tek seferlik, ana ürün) + Månad 19 kr. Kullanıcının düşündüğü 5,9 / 9,9 kr aylık reddedildi: %25 moms ve %15 Apple payından sonra 9,9 kr'den ~6,7 kr, 5,9 kr'den ~4 kr kalıyor; ayrıca düşük fiyat değeri düşük gösterir.

## Bilinen sınırlar / yapılacaklar
1. Mac'te derle, Swift hatalarını düzelt (özellikle `PDFPage.draw(with:to:)` ile döndürülmüş sayfalar, sıkıştırmanın JPEG olarak gömülüp gömülmediği, OverlayItemView'daki hareket hareketleri).
2. Simülatörde bütün akışları test et ve 3 dilde ekran görüntüsü al.
3. Tarama gerçek iPhone ister.
4. AppIcon (1024×1024) yok.
5. Gerçek gizlilik politikası sayfası lazım.
6. Ücretsiz kullanım sayacı yeniden kurulumda sıfırlanıyor (istenirse Keychain'e taşı).
7. App Store için İsveççe başlık, açıklama ve ekran görüntüleri. ASO anahtar kelimeleri: skanna, skanner, pdf, komprimera pdf, minska pdf, signera, underskrift, slå ihop pdf, dokument, blankett, Försäkringskassan.

## Senden istediğim
Mac'imdeki Claude masaüstü uygulamasında bu sohbeti açtım ve bir klasör bağladım. Projeyi oraya çıkar, XcodeGen ile oluştur, bilgisayar kullanımıyla Xcode'da derle, hataları düzelt, simülatörde çalıştır ve bana gerçek ekran görüntülerini göster.
