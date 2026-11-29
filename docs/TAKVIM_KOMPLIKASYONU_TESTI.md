# Apple Watch Takvim komplikasyonu deneyi

## iPhone ve Watch testi

1. iPhone Takvim’de **Takvimler → Takvim Ekle** ile iCloud hesabında **CareLink Test** adında yeni bir takvim açın. Takvimi paylaşmayın ve başka etkinlikler için kullanmayın. Ölçüm değeri etkinliğin başlığında görünür ve iCloud’a eşzamanlanır.
2. Depoda `xcodegen generate` çalıştırın. Xcode’da **CareLinkCalendarPoC** hedefinin Signing & Capabilities bölümünde Personal Team’i seçin. Gerekirse kullanılabilir benzersiz bir Bundle Identifier girin. Bu şemayı seçip bağlı iPhone’a Run yapın. Bu kurulum yalnızca iPhone uygulamasını içerir ve App Group gerektirmez.
3. Uygulamada Demo kapalıyken CareLink oturum dosyasını içe aktarın ve **Yenile** ile gerçek ölçümü alın. **Takvim erişimi iste** ile **Tam Erişim** verin. Listeden oluşturduğunuz iCloud takvimini seçin ve **Takvime otomatik yaz** seçeneğini kontrol edin. Bu seçenek CareLinkCalendarPoC’da varsayılan olarak açık, normal iPhone hedefinde kapalıdır. Açıkken takvimi seçmek mevcut gerçek ölçümü yazar, başarılı sonraki sorgular yeni ölçümleri işler. **Yenile** ile başarılı bir CareLink sorgusu yapın ve Takvim’de etkinliği kontrol edin. Sonraki yeni ölçümde etkinlik sayısının bir kaldığını, başlığın ve ölçüm saatinin değiştiğini kontrol edin. **Takvime test ölçümü yaz** ile manuel yazımı da deneyin. Tam erişim, gerçek takvim seçimi ve mevcut test etkinliğinin güncellenip silinmesi için gerekir.
4. Sırayla iPhone **Takvim**, Watch **Takvim** ve kadranı kontrol edin. Watch uygulamasında **Saatim → Takvim → Özel** altında test takvimini görünür yapın. Modüler gibi geniş alanı olan bir kadranda Apple **Takvim → Programınız** komplikasyonunu seçin. Ölçüm değeri, trend ve ölçüm saatini karşılaştırın. Kadran başka yakın etkinliği seçerse test için Watch’ta yalnız test takvimini görünür tutabilirsiniz.
5. Manuel yazma düğmesine tekrar basın. iPhone Takvim’de tek test etkinliği kaldığını ve Watch’ta güncellendiğini kontrol edin. Süresi geçmiş bir ölçümle **ESKİ** etiketini gözlemleyin. **Test etkinliklerini sil** ile temizleyin ve iki cihazda sonucu kontrol edin. Etkinliğin sonraki sorguda yeniden oluşturulmasını önlemek için takvim seçimini kaldırın. İzin reddini ve sonradan Ayarlar’dan kaldırmayı da deneyin. Uygulama yalnızca seçili test takvimindeki kendi işaretli etkinliklerini düzenler ve siler. Aynı adlı başka bir test takvimi seçtiyseniz önceki takvimde de temizliği çalıştırın.

## Sonuçların okunması

- **Normal** ve otomatik yazımlar, etkinliği yazım anından 30 saniye sonrasına planlar. Taze ölçümün etkinliği ölçümden 15 dakika sonra biter. Başlangıçta eski olan ölçüm **ESKİ** etiketi alır ve etkinliği 10 dakika sürer. Sync tamamlanana kadar etkinlik başlamış veya bitmiş olabilir.
- **Yaklaşan (+5 dk)** ve **Sürüyor (−1 dk)** seçenekleri yalnız manuel düğmeye uygulanır. İkisi de aynı etkinliği günceller, başlığa **TEST** ekler ve seçilen başlangıçtan itibaren 30 dakika sürer. Başlangıç ve bitişi iPhone Takvim’de doğrulayın. Aynı ölçümü kullanarak iki modu ayrı ayrı deneyin ve Watch Takvim ile kadrandaki başlıkları karşılaştırın. Yeni bir otomatik yazım zamanlamayı Normal'e döndürür. Karşılaştırma sırasında otomatik yazmayı geçici olarak kapatabilirsiniz.
- Güncel başlık iPhone’da var ama Watch Takvim’de yoksa iCloud hesabını, test takviminin Watch’ta görünürlüğünü ve eşzamanlamayı kontrol edin. Gerekirse aynı iCloud takvimine iPhone Takvim’den elle, ayırt edilebilir başlıklı yaklaşan bir etkinlik ekleyip eşzamanlamayı karşılaştırın.
- Watch Takvim güncelken **Programınız** başka başlık gösterirse aynı saat dilimindeki etkinlikleri ve gerekirse yalnız test takvimi görünürken sonucu kontrol edin. Seçimi ve yenileme zamanını watchOS yönetir. CareLink’in WidgetKit yenileme çağrıları Apple Takvim komplikasyonuna uygulanmaz.

## Arka plan testi

1. iPhone’da Arka Planda Uygulama Yenile’yi açın ve Düşük Güç Modu’nu kapatın. Uygulamayı bir kez açıp arka plana alın. Uygulamayı zorla kapatmadan, Xcode hata ayıklayıcısı bağlı değilken bekleyin.
2. Mac Konsol’da iPhone’u seçin. `com.enginkulakli.carelinkwatch` alt sisteminde `BackgroundRefresh` kategorisindeki `Background refresh started` satırı, iOS’un görevi çalıştırdığını gösterir. `CalendarRefresh` kategorisindeki `Calendar event saved (background)` satırı EventKit yazımını doğrular. Ön plan yazımı için `Calendar event saved (foreground)` satırını arayın. `Calendar write skipped` ve `Calendar write failed` kayıtları izin, seçim, tekrar ölçüm veya kayıt hatasını ayırt eder. Ölçüm, takvim kimliği ve oturum bilgileri günlüklere yazılmaz.
3. CareLink uygulamasını tekrar açmadan önce iPhone Takvim’de ölçüm saatini kontrol edin. Watch Takvim ve kadran sonucunu ayrı kaydedin.

`background refresh status: 2`, iOS ayarının kullanılabilir olduğunu gösterir. Görev isteğinin kabul edilmesi gelecekteki çalıştırmayı garanti etmez. iOS uygulamayı uyandırmazsa arka planda CareLink sorgusu ve Takvim güncellemesi gerçekleşmez. Aynı veya daha eski ölçüm, var olan etkinliğin süresini otomatik olarak uzatmaz. Arka plan görevi, iCloud eşzamanlaması ve kadran yenilemesi için beş dakikalık garanti yoktur.

App Group uyarıları özel Watch komplikasyonu ve iPhone widget paylaşımıyla ilgilidir. `CareLinkCalendarPoC` yalnız iPhone hedefini derler ve EventKit üzerinden Apple Takvim’i kullanır. Bu şema App Group gerektirmez.

[Apple EventKit izinleri](https://developer.apple.com/documentation/eventkit/accessing-calendar-using-eventkit-and-eventkitui) · [Watch Takvim ayarları](https://support.apple.com/en-euro/guide/watch/apd1b51754cc/watchos) · [Apple arka plan zamanlaması](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate)

## Arka planı tek oturumda tanılama

1. Bu daldan `CareLinkCalendarPoC` şemasını mevcut iPhone kurulumunun üzerine yükleyin.
   Demo kapalı, **Takvime otomatik yaz** açık ve iPhone’da **Arka Planda Uygulama Yenile** etkin olsun.
   Mac Konsol’da iPhone’u seçip `com.enginkulakli.carelinkwatch` alt sistemini filtreleyin.
   Uygulamayı bir kez açın, Xcode hata ayıklayıcısından ayırın ve Ana Ekran’a dönün.
   Uygulama değiştiricisinden yukarı kaydırıp kapatmayın. **Yenile**'ye basmanız gerekmez.
2. `Refresh handler registered: true` başlatma kaydını, `Refresh request accepted` veya
   `already pending` isteği, `Background refresh delivered` ise iOS'un görevi teslim ettiğini gösterir.
   Teslimden sonra sorgu sonucuna, `Calendar event saved (background)` veya yazımın atlanma
   nedenine ve aynı çalışma kimliğinin `completed` satırına bakın. `expired: true` iOS’un süre
   sonu çağrısının çalışmayı bitirdiğini gösterir. `success: true` CareLink sorgusunun tamamlandığını
   gösterir. EventKit kaydı için ayrı Takvim satırına bakın. Kabul veya bekleme kaydı olup teslim
   kaydı yoksa gözlem süresinde görev teslimi doğrulanmamıştır. Beş dakika beklemek tek başına
   bir hata ölçütü değildir.
3. `saved (background)` görülürse logdaki UTC başlangıç ve bitiş saatlerini iPhone Takvim’deki
   etkinlikle karşılaştırın. Watch Takvim’de **aynı başlık ve ölçüm saati** görünürse o etkinlik saate
   ulaşmıştır. Etkinlik yaklaşırken veya sürerken Modüler kadrandaki **Programınız** alanına bakın.
   Etkinlik aralığı geçmişse ve kadran testi hâlâ açık kaldıysa, mevcut ölçümü bir kez
   **Yaklaşan (+5 dk)** ile yazın. Bu test etkinliği 30 dakika sürer. Test sırasında yeni bir otomatik
   yazımın pencereyi değiştirmemesi için otomatik yazmayı geçici olarak kapatıp ardından yeniden açın.

Doğal iOS teslimi görülmezse geliştirici, [Apple’ın cihaz üzerindeki Xcode tanılama adımlarıyla](https://developer.apple.com/documentation/backgroundtasks/starting-and-terminating-tasks-during-development)
başlatma ve süre sonu yollarını ayrı ayrı sınayabilir. Bu işlem doğal zamanlamayı doğrulamaz.
