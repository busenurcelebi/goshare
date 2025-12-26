# GoShare — Güvenli ve Akıllı Yolculuk Paylaşım Uygulaması

GoShare, Flutter ile geliştirilen ve Supabase altyapısı kullanan bir yolculuk paylaşım (ride-sharing) mobil uygulamasıdır. Uygulama; kimlik doğrulama, ilan oluşturma/listeleme, katılım yönetimi ve ilan bazlı mesajlaşma özelliklerini içerir.

## Özellikler
- Kullanıcı kayıt / giriş (Supabase Auth)
- İlan (yolculuk) oluşturma, düzenleme, listeleme
- İlana katılım ve kontenjan (kapasite) kontrolü
- İlan bazlı sohbet / mesajlaşma
- Profil görüntüleme ve güncelleme
- Şehir / ilçe seçim desteği

## Teknoloji Yığını
- Flutter (Dart)
- Supabase (Auth + PostgreSQL + Realtime)
- PostgreSQL

## Kurulum ve Çalıştırma
```bash
flutter pub get
flutter run
