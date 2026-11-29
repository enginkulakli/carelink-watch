# Apple Watch Takvim komplikasyonu deneyi

## iPhone ve Watch testi

1. iPhone Takvim’de **Takvimler → Takvim Ekle** ile iCloud hesabında **CareLink Test** adında yeni bir takvim açın. Takvimi paylaşmayın ve başka etkinlikler için kullanmayın. Ölçüm değeri etkinliğin başlığında görünür ve iCloud’a eşzamanlanır.
2. Depoda `xcodegen generate` çalıştırın. Xcode’da **CareLinkCalendarPoC** hedefinin Signing & Capabilities bölümünde Personal Team’i seçin. Gerekirse kullanılabilir benzersiz bir Bundle Identifier girin. Bu şemayı seçip bağlı iPhone’a Run yapın. Bu kurulum yalnızca iPhone uygulamasını içerir ve App Group gerektirmez.
3. Uygulamada Demo kapalıyken CareLink oturum dosyasını içe aktarın ve **Yenile** ile gerçek ölçümü alın. **Takvim erişimi iste** ile **Tam Erişim** verin. Listeden oluşturduğunuz iCloud takvimini seçin. **Yenile** ile başarılı bir CareLink sorgusu yapın ve Takvim’de otomatik oluşan etkinliği görün. Sonraki yeni ölçümde etkinlik sayısının bir kaldığını, başlığın ve ölçüm saatinin değiştiğini kontrol edin. **Takvime test ölçümü yaz** ile manuel yazımı da deneyin. Tam erişim, gerçek takvim seçimi ve mevcut test etkinliğinin güncellenip silinmesi için gerekir.
4. Sırayla iPhone **Takvim**, Watch **Takvim** ve kadranı kontrol edin. Watch uygulamasında **Saatim → Takvim → Özel** altında test takvimini görünür yapın. Modüler gibi geniş alanı olan bir kadranda Apple **Takvim → Programınız** komplikasyonunu seçin. Ölçüm değeri, trend ve ölçüm saatini karşılaştırın. Kadran başka yakın etkinliği seçerse test için Watch’ta yalnız test takvimini görünür tutabilirsiniz.
5. Manuel yazma düğmesine tekrar basın. iPhone Takvim’de tek test etkinliği kaldığını ve Watch’ta güncellendiğini kontrol edin. Süresi geçmiş bir ölçümle **ESKİ** etiketini gözlemleyin. **Test etkinliklerini sil** ile temizleyin ve iki cihazda sonucu kontrol edin. Etkinliğin sonraki sorguda yeniden oluşturulmasını önlemek için takvim seçimini kaldırın. İzin reddini ve sonradan Ayarlar’dan kaldırmayı da deneyin. Uygulama yalnızca seçili test takvimindeki kendi işaretli etkinliklerini düzenler ve siler. Aynı adlı başka bir test takvimi seçtiyseniz önceki takvimde de temizliği çalıştırın.

## Sonuçların okunması

Etkinlik 30 saniye sonrasına planlanır. Taze bir ölçümün etkinliği, ölçüm 15 dakikalık eşiğe ulaştığında sona erer. Yazılan etkinliğin başlangıcında süresi dolmuş ölçümün başlığı **ESKİ** etiketi alır ve etkinlik 10 dakika sürer. watchOS, hangi etkinliğin kadrana çıkacağına ve ne zaman yenileneceğine karar verir. Takvim uygulamasındaki görünürlük ile kadrandaki görünürlüğü ayrı ayrı kaydedin.

## Arka plan testi

1. iPhone’da Arka Planda Uygulama Yenile’yi açın ve Düşük Güç Modu’nu kapatın. Uygulamayı bir kez açıp arka plana alın. Uygulamayı zorla kapatmadan, Xcode hata ayıklayıcısı bağlı değilken bekleyin.
2. Mac Konsol’da iPhone’u seçin. `com.enginkulakli.carelinkwatch` alt sisteminde `BackgroundRefresh` kategorisindeki `Background refresh started` satırı, iOS’un görevi çalıştırdığını gösterir. `CalendarRefresh` kategorisindeki `Calendar event saved (background)` satırı EventKit yazımını doğrular. Ölçüm, takvim kimliği ve oturum bilgileri günlüklere yazılmaz.
3. CareLink uygulamasını tekrar açmadan önce iPhone Takvim’de ölçüm saatini kontrol edin. Watch Takvim ve kadran sonucunu ayrı kaydedin.

`background refresh status: 2`, iOS ayarının kullanılabilir olduğunu gösterir. Görev isteğinin kabul edilmesi gelecekteki çalıştırmayı garanti etmez. iOS uygulamayı uyandırmazsa arka planda CareLink sorgusu ve Takvim güncellemesi gerçekleşmez. Aynı veya daha eski ölçüm, var olan etkinliğin süresini otomatik olarak uzatmaz. Arka plan görevi, iCloud eşzamanlaması ve kadran yenilemesi için beş dakikalık garanti yoktur.

App Group uyarıları özel Watch komplikasyonu ve iPhone widget paylaşımıyla ilgilidir. `CareLinkCalendarPoC` yalnız iPhone hedefini derler ve EventKit üzerinden Apple Takvim’i kullanır. Bu şema App Group gerektirmez.

[Apple EventKit izinleri](https://developer.apple.com/documentation/eventkit/accessing-calendar-using-eventkit-and-eventkitui) · [Watch Takvim ayarları](https://support.apple.com/en-euro/guide/watch/apd1b51754cc/watchos) · [Apple arka plan zamanlaması](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate)
