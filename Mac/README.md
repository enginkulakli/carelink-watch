# Mac menü çubuğunda CareLink
macOS 13 veya üzeri gerekir. Dalın tamamını indirin, ZIP’i açın ve Mac/CareLinkMenu.xcodeproj dosyasını Xcode ile açın. CareLinkMenu ve My Mac seçiliyken ⌘R ile başlatın. Yerel imza için Sign to Run Locally yeterlidir.

Menü çubuğunda Veri yok simgesini tıklayın. “CareLink oturumunu içe aktar…” ile terminalde çalışan EU Care Partner oturumunuzun logindata.json dosyasını seçin. Tek bağlı hasta desteklenir. Oturum Anahtar Zinciri’nde saklanır. Saat dilimsiz pompa ölçümleri Türkiye saati kabul edilir.

Kalıcı kurulum için Xcode’da Product → Show Build Folder in Finder ile Products klasöründe CareLinkMenu.app dosyasını bulun, Xcode çalışmasını durdurun, uygulamayı Uygulamalar klasörüne kopyalayıp açın. İsterseniz Sistem Ayarları → Genel → Giriş Öğeleri bölümüne bu kopyayı ekleyin.

Başarılı sorgular yaklaşık beş dakika aralıklıdır. Aynı ölçümün zamanı korunur. Menü çubuğu sensör saatini Türkiye saatiyle gösterir. On beş dakikadan itibaren açılır menüde ölçümün güncel olmadığı belirtilir. Uyku sırasında sorgulama durur. Uyanınca süresi gelen sorgu çalışır. Geçici hatalarda tekrar aralığı 1 dakikadan 15 dakikaya kadar yükselir. Süresi dolan ve yenilenemeyen oturum için yeniden içe aktarma gerekir. Bu gösterge alarm üretmez.
