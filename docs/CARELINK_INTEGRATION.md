# CareLink entegrasyonu: kaynak incelemesi

## Birincil referans
https://github.com/ondrej1024/carelink-python-client

- MiniMed 780G ve Care Partner (takipçi) hesabı desteği beyan ediyor.
- EU keşif adresi ve Care Partner API akışını kullanıyor.
- İlk oturum açma tarayıcı + CAPTCHA gerektiriyor; MFA desteklenmiyor.
- Token yenileme kodu var.
- Python modülü iOS içinde doğrudan çalıştırılmayacak; önce protokol ve yetkili erişim test edilecek.

## Alternatif
https://github.com/domien-f/carelink-bridge

- EU varsayılanı ve 300 saniye veri alma aralığı.
- Node.js sürecinin sürekli çalışması ve Nightscout kurulumu gerekiyor; ilk tercihte ek sunucu istemiyoruz.

## Uygulama planı
1. Örnek veri ile iPhone ve Watch arayüzünü tamamla.
2. Gerçek CareLink takipçi hesabıyla kimlik doğrulamayı güvenli test ortamında doğrula.
3. Mümkünse Swift URLSession + Keychain ile iPhone istemcisini oluştur.
4. Gerçek veriyi WatchConnectivity ile saate gönder, WidgetKit ile komplikasyonda göster.
5. Veri zaman damgası 15 dakikayı aşarsa 'ESKİ VERİ' göster.
6. iOS arka plan yenilemesi ve Watch komplikasyonu için kesin 5 dakika sözü verme.

## Güvenlik
- CareLink şifresi, token, logindata.json, .env ve gerçek çocuk sağlık verileri GitHub'a konmaz.
- Bu üçüncü taraf entegrasyon resmî Medtronic API'si değildir, değişebilir.
- Uygulama yalnızca yardımcı görüntüleme amaçlıdır; klinik alarm/tedavi kararlarında resmî sistem kullanılmalıdır.
