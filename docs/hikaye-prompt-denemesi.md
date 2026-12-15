# Masal promptu (v2) ve deneme aracı

**Durum (9 Aralık 2026):** A/B denemesi yapıldı, **v2 seçildi ve kodda canlı prompt yapıldı**. Sunucuya henüz yüklenmedi (deploy bekliyor).
Eski prompt `backend/functions/tools/story_v1.js` olarak arşivde.

## Karar ve gerekçe

24 masal yazdırıldı (8 istek × 3 sürüm: eski v1, yeni v2, yeni uzun v2long). Okuma sonuçları:

| | v1 (eski) | v2 | v2long |
|---|---|---|---|
| Ders cümleyle söyleniyor | 8 masalın 8'inde | 1'inde | ~0 |
| Duygu etiketi ("mutlu oldu") | 13 | 0 | 4 |
| Çıkış tokenı (ortalama) | 2,3 bin | 3,3 bin (×1,4) | 6,0 bin (×2,6) |
| Süre (ortalama / en uzun) | 24 / 30 sn | 33 / 55 sn | 56 / 91 sn |
| Tahmini Claude maliyeti / masal | ~3 sent | ~5 sent | ~8 sent |

- **v2 neden iyi:** olaylar neden-sonuçlu, dostun huyu çözümün anahtarı, nakarat sesli okumayı güzelleştiriyor, ders davranıştan anlaşılıyor, Sakin/Uykulu masallar uykuya bağlanıyor. Eski sürümde çözüm bazen gökten iniyordu.
- **v2long neden alınmadı:** 8 yaşta en iyi metinleri verdi ama çıkış tokenı 2,6 kat, süre 56 sn, hedeflediği uzunluğa ulaşamıyor ve 3 masalda yönerge terimleri metne sızdı. 7+ yaş için ileride ayrıca denenebilir.
- Her hücre tek örnek; sonuç güçlü bir izlenim, kesin ölçü değil.

## Kodda ne değişti

- `story.js`: v2 talimatı, üç iskelet türü (`ARCS`, `pickArc`), `STORY_SCHEMA` (`plot_outline` ilk alan), uzunluk profilleri (canlıda yalnızca standart).
- `index.js`: şema artık `story.js`'ten gelir; her masala rastgele bir iskelet türü verilir (`pickArc()`); günlüğe `arc` yazılır. `plot_outline` istemciye gitmez ve loglanmaz.
- **Denemeden sonra yapılan iki düzeltme:**
  - Kahraman evden/kamp yerinden uzaklaşırken bir büyüğe haber verir (denemede v2'de Mert ve Ela haber vermeden çıkıyordu).
  - Cümle uzunluğu hedefleri gerçekçi yapıldı: 6–8, 7–10, 8–12 kelime (önceden 9–15 isteniyordu, model hep 5–7 yazdı).
- Bu iki düzeltme canlı Claude ile **yeniden denenmedi**. Yayından önce küçük bir kontrol önerilir (aşağıda).
- **Kahraman görünümü (sonradan eklendi):** her masalda kahraman aynı "tipik" yüzle çiziliyordu (24 masalın çıktısında erkekler hep "açık zeytin ten, kısa dağınık koyu kahverengi saç, iri kahverengi göz", kızlar "dalgalı koyu kahverengi saç, ela göz, çil"; sarı yağmurluk, kırmızı bot, turkuaz renkler tekrar ediyordu). Artık `appearance.js` her masal için ten, saç modeli ve rengi, göz, ayırt edici ayrıntı ve kıyafet renklerini rastgele seçer; `buildUserPrompt(input, { arc, appearance })` bunları isteğe yazar, Claude `character_description` alanına aynen İngilizce yazar ve yalnızca yaşı ile kıyafetin türünü ekler.
  - Seçim masal başınadır: aynı çocuk için her masalda yeni bir görünüm çıkar. Çocuğun her masalda aynı görünmesi istenirse tek değişiklik `index.js` `callClaude`: `pickAppearance`'a ad + cinsiyetten türetilen sabit bir rastgele sayı üreteci vermek.
  - Doğrulama (`resolveCharacterDescription`): tarif İngilizce (Türkçe harf yok), 600 karakteri aşmayan, "N-year-old" içeren ve seçilen ten/saç/göz/ayrıntıyı içeren bir yazı değilse sunucunun kurduğu tarif kullanılır. Masal bunun yüzünden başarısız olmaz. Günlükte `lookFallback: true` görünür; sık görünüyorsa talimat sıkılaştırılmalı. Bu, A/B denemesinde bir masalda `character_description` alanına Türkçe iskelet metni taşan hatayı da kapatır.
  - Deneme aracı (`tools/story-ab.js`) v2 sürümlerine de görünüm verir ve `ozet.md` sonunda Claude'un görünümü aynen yazıp yazmadığını sayar.
  - Resim modelinin seçilen görünümleri çizip çizmediğini görmek için: `tools/resim/5-gorunum.js` (`--kuru` ücretsiz; `eski` ve yeni her biri ~0,05 $).
- Güvenlik kuralları eski sürümle harfi harfine aynı.
- **Dost adı (sonradan eklendi):** Claude dostun adını hep aynı birkaç addan seçiyordu (24 masalın 15'inde Pamuk, Pofuk/Pofuduk/Pofi, Bipo ya da Fındık; Tavşana da Köpeğe de Pamuk, Robota da Uzaylıya da Bipo). Artık `companion.js` adı sunucuda her masal için bir listeden seçer ve isteğe yazar (`buildUserPrompt(input, { ..., companionName })`); sistem komutu "verildiği gibi kullan, başka ad uydurma, ekleri kesme işaretiyle ayır" der.
  - Listeler: genel (hayvanlar ve serbest yazılan dostlar, 109 ad), robot (26), uzaylı (20), büyücü/peri/tekboynuz (20). Tür, seçilen ya da yazılan metinden bulunur (`robot`, `uzaylı`, `büyücü`...); yazılan metin ada hiç yansıtılmaz. Eski sorunlu adlar bilerek listelerde yok.
  - Çocuğun adıyla aynı ad seçilmez. Sevgi eki taşıyan ya da olumsuz anlam çağrıştırabilecek sözcükler listeye alınmadı.
  - Günlükte `friendNamed` (doğru/yanlış) görünür: Claude verilen adı kullandı mı. Ad ve metin günlüğe yazılmaz. Sık `false` görünürse talimat sıkılaştırılmalı.
  - Sınırı: ad masal başına seçilir; aynı kullanıcıya art arda aynı adın çıkma ihtimali yaklaşık %1'dir ama sıfır değildir (sunucu önceki masalları hatırlamaz, gizlilik gereği hatırlamamalı). İnsan ya da dede/anneanne gibi serbest yazılan dostlara da genel listeden ad gelir; bu nadir bir durumdur.
  - Deneme aracı v2 sürümlerine dost adını da verir; `ozet.md` sonunda "Dost adı" satırı Claude'un adı kullanıp kullanmadığını sayar.
- Testler: sunucu 231/231.

## Yayınlama

`backend\functions` klasöründe, cmd: `set FUNCTIONS_DISCOVERY_TIMEOUT=60` sonra `firebase deploy --only functions`.
Bu, fiyat paketleri kodunu da (`credits.js`) yükler. Geri alma: git geçmişi ya da `tools/story_v1.js`'teki eski talimatı `story.js`'e geri taşımak.

Yayından sonra:
- Cloud Logs'ta "Masal uzunluğu" kaydında `words` ve `arc` görünür.
- Beklenen süre ortalama ~33 sn, en uzun ~55 sn (zaman aşımı 150 sn).
- Birkaç gerçek masalı kendiniz okuyun, özellikle Sakin ve Korkunç tonlu olanları.

## Deneme aracını kullanma

Yeni bir prompt denerken `story.js`'e değil kopyasına yazın, `tools/story-ab.js` içindeki `ARMS`'a yeni bir sürüm olarak ekleyin.
Sürümler: `v1` = arşivdeki eski, `v2` = şu an canlıdaki, `v2long` = canlıdakinin uzun profili.

`backend\functions` klasöründe, cmd:

1. **Çağrısız önizleme:** `node tools\story-ab.js --dry-run` (istemler `tools\out\...\prompts\` klasörüne yazılır)
2. **Anahtar:** `set ANTHROPIC_API_KEY=...` (kendi anahtarınız; betik onu hiçbir yere yazmaz)
3. **Küçük kontrol (2 çağrı):** `node tools\story-ab.js --inputs 4,3 --arms v2` (Mert ve Ela: büyüğe haber veriliyor mu?)
4. **Hepsi (8 istek × 3 sürüm = 24 çağrı):** `node tools\story-ab.js`
   Yarıda kesilirse aynı klasörle devam eder: `node tools\story-ab.js --out <klasör>`

Çıktı (`tools\out\story-ab-<tarih>\`, git'e girmez): `okuma\` (sürümler karışık ve isimsiz, önce bunları okuyun), `anahtar.json`, `ozet.md`, `raw\`, `prompts\`.
Ölçümler gösterge; en güvenilir yol metni okumak. Ölçülerin ayrıntısı: `tools/story_metrics.js`.

## Sonraya kalanlar

- Dost adı listeleri zamanla büyütülebilir (`companion.js`); her yeni ad testten geçmeli (tek sözcük, Türkçe harf, başka listede yok, eski sorunlu adlar yok).
- Prompt caching: system prompt her çağrıda aynı, giriş maliyetini düşürebilir (v2'de giriş tokenı eskinin 2,1 katı).
- v2long'u yalnızca 7+ yaşta denemek.
- Deneme için oluşturulan Console anahtarını silin; kayıtlı değişkeni de kaldırın: cmd'de `reg delete HKCU\Environment /v ANTHROPIC_API_KEY /f`.
