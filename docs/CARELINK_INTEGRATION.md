# CareLink canlı veri prototipi

iPhone, Mac testinde kullanılan [CareLink Python istemcisinin](https://github.com/ondrej1024/carelink-python-client) Türkiye/EU takipçi oturumunu içe aktarır. Giriş Medtronic sayfasında Mac üzerinden yapılır. iPhone kayıtlı oturumu aygıta özel Keychain’de tutar ve erişim yetkisi sona erdiğinde yenilemeyi bir kez dener. Oturum dosyası parola kadar hassastır. Aktarım için yalnızca güvenilen yerel bir yöntem, örneğin AirDrop, kullanın. Dosyayı iPhone’da yerel depodan seçin ve içe aktarma sonrası aktarım kopyasını silin. GitHub, sohbet, e-posta ve bulut klasörlerine yüklemeyin. Aynı oturum dosyasını Mac ve iPhone’da eşzamanlı sorgulamayın; yenileme anahtarı değişebilir.

Takipçi hesabında tam bir bağlı hasta bulunmalıdır. Ölçümün birimi API yanıtında açıkça mg/dL olmalıdır. Saat dilimi içermeyen ölçümler için pompa gerçekten İstanbul saatindeyse uygulamadaki İstanbul seçeneğini açın. Ölçüm tekrarlanırsa ölçüm zamanı ilerletilmez. WatchConnectivity son görüntü durumunu aktarır. Watch uygulaması ve komplikasyon ölçüm 15 dakikaya ulaştığında eski veri durumunu gösterir. Komplikasyonun veriyi paylaşabilmesi için iki Watch hedefi aynı imzalı App Group’a ihtiyaç duyar.

Uygulama iPhone ön plandayken açılışta ve yaklaşık beş dakikada bir sorgular. iOS arka plan yenilemesinin en erken zamanı beş dakika sonrasıdır. İşletim sistemi bu işi daha geç çalıştırabilir veya hiç çalıştırmayabilir. WatchConnectivity teslimatı ve WidgetKit görünüm güncellemesi de sistemin zamanlamasına bağlıdır. Demo açıkken iPhone sentetik veriyi etiketler ve canlı sorguyu durdurur.

## Cihaz doğrulaması

1. `xcodegen generate` ile projeyi üretin. Xcode’da uygun imzalama ekibini seçip iPhone’a ve eşlenmiş Watch’a yükleyin. Komplikasyon için iki Watch hedefine aynı App Group’u ekleyin. Personal Team bu yetkiyi sağlayamıyorsa Watch uygulaması kendi yerel önbelleğini kullanabilir, komplikasyona veri aktarımı doğrulanamaz.
2. Mac test istemcisinin oluşturduğu EU takipçi oturumunu iPhone’da **Mac oturum dosyasını aktar** ile açın. Saati ve birimi resmî CareLink uygulamasıyla karşılaştırın.
3. iPhone, Watch ve kadranda aynı ölçüm zamanını doğrulayın. Yaklaşık beş dakika sonra yeni bir ölçüm geldiğinde üç ekranı yeniden karşılaştırın.
4. Canlı akışı kesip 15 dakikadan sonra eski veri göstergesini kontrol edin. Demo modunda üç yüzeyde de demo etiketini ve bağlantıyı kestikten sonra Watch’taki verinin temizlenmesini doğrulayın.

Görüntüleme amaçlı bu prototip üçüncü taraf CareLink uç noktalarını kullanır. Tedavi kararları için resmî uygulama ve pompa verilerini kullanın.
