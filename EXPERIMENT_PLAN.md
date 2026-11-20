# CareLink Watch – deney planı

Amaç: CareLink Connect takipçi hesabından alınabilen glikoz verisini iPhone ve Apple Watch kadranında göstermek.

## Aşamalar
1. **Sahte veriyle arayüz**: iPhone ekranı ve watchOS WidgetKit komplikasyonu.
2. **CareLink erişim araştırması**: Türkiye bölgesi, takipçi hesabı, izinler ve kullanılabilir veri aktarım yöntemi. Kimlik bilgileri GitHub'a konmaz.
3. **iPhone veri katmanı**: Elle yenileme, son başarılı ölçüm zamanı, hata ve gecikme göstergesi.
4. **Arka plan denemesi**: BGAppRefreshTask ile iOS'un izin verdiği aralıkları gerçek cihazda ölçme; kesin 5 dakika vaadi yok.
5. **Saat senkronizasyonu**: WatchConnectivity ile son ölçümü aktarma; WidgetKit yenileme bütçesine uyma.
6. **Pil testi**: 24 saatlik karşılaştırmalı test; iPhone/Watch pil kullanımı ve veri gecikmesi kaydı.

## Güvenlik
- Bu bir görüntüleme prototipidir; insülin dozu, alarm veya tedavi kararları için kullanılmaz.
- 15 dakikadan eski veriyi belirgin şekilde **ESKİ VERİ** olarak göster.
- Bağlantı kopunca son değeri güncelmiş gibi sunma.
- Hesap şifresi, erişim belirteci ve çocuk sağlık verilerini repoya veya loglara yazma.
- Gerçek CareLink entegrasyonu henüz doğrulanmadı.

## İlk doğrulama ölçütleri
- CareLink takipçi hesabıyla yetkili veri erişimi mümkün mü?
- Uygulama açık/arka planda/telefon kilitliyken son veri kaç dakika gecikiyor?
- Kadran komplikasyonu gerçek cihazda ne sıklıkla yenileniyor?
