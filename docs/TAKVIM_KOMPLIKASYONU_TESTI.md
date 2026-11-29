# Apple Watch Takvim komplikasyonu deneyi

## iPhone ve Watch testi

1. iPhone Takvim’de **Takvimler → Takvim Ekle** ile iCloud hesabında **CareLink Test** adında yeni bir takvim açın. Takvimi paylaşmayın ve başka etkinlikler için kullanmayın. Ölçüm değeri etkinliğin başlığında görünür ve iCloud’a eşzamanlanır.
2. Depoda `xcodegen generate` çalıştırın. Xcode’da **CareLinkCalendarPoC** hedefinin Signing & Capabilities bölümünde Personal Team’i seçin. Gerekirse kullanılabilir benzersiz bir Bundle Identifier girin. Bu şemayı seçip bağlı iPhone’a Run yapın. Bu kurulum yalnızca iPhone uygulamasını içerir ve App Group gerektirmez.
3. Uygulamada Demo kapalıyken CareLink oturum dosyasını içe aktarın ve **Yenile** ile gerçek ölçümü alın. **Takvim erişimi iste** ile **Tam Erişim** verin. Listeden oluşturduğunuz iCloud takvimini seçip **Takvime test ölçümü yaz** düğmesine basın. Tam erişim, gerçek takvim seçimi ve mevcut test etkinliğinin güncellenip silinmesi için gerekir.
4. Sırayla iPhone **Takvim**, Watch **Takvim** ve kadranı kontrol edin. Watch uygulamasında **Saatim → Takvim → Özel** altında test takvimini görünür yapın. Modüler gibi geniş alanı olan bir kadranda Apple **Takvim → Programınız** komplikasyonunu seçin. Ölçüm değeri, trend ve ölçüm saatini karşılaştırın. Kadran başka yakın etkinliği seçerse test için Watch’ta yalnız test takvimini görünür tutabilirsiniz.
5. Aynı düğmeye tekrar basın. iPhone Takvim’de tek test etkinliği kaldığını ve Watch’ta güncellendiğini kontrol edin. Süresi geçmiş bir ölçümle **ESKİ** etiketini gözlemleyin. **Test etkinliklerini sil** ile temizleyin ve iki cihazda sonucu kontrol edin. İzin reddini ve sonradan Ayarlar’dan kaldırmayı da deneyin. Uygulama yalnızca seçili test takvimindeki kendi işaretli etkinliklerini düzenler ve siler. Aynı adlı başka bir test takvimi seçtiyseniz önceki takvimde de temizliği çalıştırın.

## Sonuçların okunması

Etkinlik 30 saniye sonrasına planlanır. Taze bir ölçümün etkinliği, ölçüm 15 dakikalık eşiğe ulaştığında sona erer. Yazılan etkinliğin başlangıcında süresi dolmuş ölçümün başlığı **ESKİ** etiketi alır ve etkinlik 10 dakika sürer. watchOS, hangi etkinliğin kadrana çıkacağına ve ne zaman yenileneceğine karar verir. Takvim uygulamasındaki görünürlük ile kadrandaki görünürlüğü ayrı ayrı kaydedin.

Bu aşamada EventKit’e yazma yalnızca düğmeyle yapılır. İkinci aşamada yazma otomatikleştirilse bile iPhone CareLink sorgusu arka planda başlamaz veya tamamlanmazsa yeni ölçüm oluşmaz. Takvim senkronu ancak yazılmış etkinliği taşır. iOS’un arka plan zamanlaması, takvim eşzamanlaması ve kadran güncellemesi için beş dakikalık garanti yoktur.

[Apple EventKit izinleri](https://developer.apple.com/documentation/eventkit/accessing-calendar-using-eventkit-and-eventkitui) · [Watch Takvim ayarları](https://support.apple.com/en-euro/guide/watch/apd1b51754cc/watchos) · [Apple arka plan zamanlaması](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate)
