# Masal Uygulaması — Backend Proxy Kurulumu

## Ön koşullar
- Node.js kurulu olmalı (v20 önerilir)
- Bir Firebase projesi oluşturulmuş olmalı (console.firebase.google.com)

## Kurulum adımları

### 1. Firebase CLI kur (bilgisayarında kurulu değilse)
```
npm install -g firebase-tools
firebase login
```

### 2. Bu klasörü projenle bağla
Bu `backend` klasörünü kendi bilgisayarına indir, içine gir:
```
cd backend
firebase init functions
```
Sorulduğunda:
- "Use an existing project" → Firebase Console'da oluşturduğun projeyi seç
- Language → **JavaScript**
- ESLint → istersen hayır de (kolaylık için)
- "Overwrite index.js?" → **HAYIR** de (bizim yazdığımız dosya kalsın)
- "Overwrite package.json?" → **HAYIR** de

### 3. Bağımlılıkları yükle
```
cd functions
npm install
```

### 4. API anahtarlarını güvenli şekilde tanımla
Bu komutlar, anahtarları Google Cloud Secret Manager'a kaydeder — kod içinde asla açık yazılmaz:
```
firebase functions:secrets:set CLAUDE_API_KEY
firebase functions:secrets:set FAL_API_KEY
```
Her komuttan sonra terminalde anahtarı yapıştırman istenecek (Anthropic Console'dan ve fal.ai Dashboard'dan aldığın anahtarlar).

### 5. Deploy et
```
firebase deploy --only functions
```
Bu işlem birkaç dakika sürebilir. Bitince terminalde fonksiyonun URL'si/adı görünecek.

## Test etme
Deploy sonrası, Firebase Console → Functions sekmesinden `generateStory` fonksiyonunu görebilirsin. Loglara bakmak için:
```
firebase functions:log
```

## Flutter tarafında kullanım
`flutter_story_service.dart` dosyasındaki örnek kodu kullan — `cloud_functions` paketini
projene eklemen yeterli, API anahtarlarıyla hiç uğraşman gerekmiyor.

## Maliyet notu
- Firebase Cloud Functions'ın cömert bir ücretsiz katmanı var (aylık 2 milyon çağrı)
- Asıl maliyet Claude API ve fal.ai kullanımından gelir — bunlar ayrı ayrı faturalandırılır,
  Firebase Console'dan değil, Anthropic Console ve fal.ai Dashboard'dan takip edilir
