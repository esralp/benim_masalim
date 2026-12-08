---
name: project-image-models
description: "Resim modelleri: öncelik sırası FLUX 3 Klein (etkin), FLUX 3.1 Fast, Kontext pro; ölçülen maliyetler ve değiştirme yolu (2026-12-08)"
metadata:
  type: project
---

**Kullanıcı kararı (2026-12-08):** kullanılacak üç resim modeli, öncelik sırasıyla:
1. **FLUX 3 Klein** — şimdilik etkin olan
2. **FLUX 3.1 Fast**
3. **FLUX.1 Kontext pro**

**Değiştirmek için:** `backend/functions/config.js` → `IMAGE_MODEL` (`flux3-klein` / `flux31-fast` / `kontext-pro`) +
`firebase deploy --only functions`. Adres ve ayarlar `backend/functions/images.js` → `MODELS`. Kendiliğinden yedek
modele geçiş YOK (istenmedi). Resimler `IMAGES_ENABLED = true` (aynı gün açıldı).

**Ölçülen maliyet** (kullanıcı fal.ai bakiyesinden; 1 örnek masal = karakter kartı + 4 sayfa):

| Model | Dolar | Gözlem (tek masal) |
|---|---|---|
| FLUX 3 Klein | 0,05 | en ucuz, en hızlı; kahramanın boyu/yüzü sayfadan sayfaya biraz oynuyor |
| FLUX 3.1 Fast | 0,10 | denemede en iyisi |
| Kontext pro | 0,20 | tutarlı ama küçük yaşta gösteriyor |
| FLUX.2 dev (listede değil) | 0,08 | tutarlı, sade |

Kur ~51 TL; masal metni (Claude) ayrıca ~2 TL (tahmin). Klein ile masal başı toplam ~4,5 TL.
Eski uygulamalar (≤1.0.7) karakter kartı istemez: 4 resim çizilir.

**Sıradaki:** kullanıcı toplam maliyeti hesaplayıp farklı bir strateji kuracak. Deneme araçları
`backend/tools/resim/` (gerçek denemeyi kullanıcı kendisi çalıştırır). Bkz. [[project-payment-system]],
[[project-deploy-state]].
