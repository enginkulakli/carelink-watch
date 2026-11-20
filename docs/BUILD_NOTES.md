# Derleme notları

Bu depo henüz bir Xcode projesi (.xcodeproj) içermiyor. Swift kaynak dosyaları iskelet niteliğindedir; gerçek cihazda derleme ve test yapılmadı.

## Önerilen target'lar
- iOS App: iPhone/GlucoseHomeView.swift, iPhone/GlucoseStore.swift, iPhone/CareLink*.swift, iPhone/ReadingFreshness.swift, iPhone/WatchReadingSender.swift, Shared/*.swift
- watchOS App: WatchApp/*.swift, Shared/*.swift
- watchOS Widget Extension: WatchWidget/GlucoseComplication.swift, Shared/*.swift, WatchApp/WatchReadingReceiver.swift (ortak depolama kısmı ayrı modüle taşınmalı)

Her target içinde yalnızca bir @main bulunmalı. iOS ve watchOS deployment target'ları kullanılacak Xcode ve Watch 8 işletim sistemiyle uyumlu seçilmeli.

App Group 'group.com.carelinkwatch.shared' örnek kimliktir: geliştirici hesabına ait benzersiz bir App Group tanımlanmalı, hem Watch App hem Widget Extension'a entitlement olarak eklenmelidir.

## Henüz yapılmayanlar
- Gerçek CareLink API oturumu ve veri ayrıştırma
- Arka plan güncelleme görevleri
- Xcode proje/target yapılandırması ve imzalama
- Gerçek cihaz testleri ve pil ölçümleri

Gerçek CareLink şifreleri, token'lar ve çocuk sağlık verileri GitHub'a yüklenmemelidir.
