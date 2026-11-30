const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const root = path.join(__dirname, "..", "..");
const policy = fs.readFileSync(path.join(root, "hosting", "gizlilik.html"), "utf8");
const source = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");
const days = (name) => Number(source.match(new RegExp("const " + name + " = ([0-9]+);"))[1]);

test("gizlilik politikası Firebase Hosting ile /gizlilik adresinde yayınlanır", () => {
  const firebaseJson = JSON.parse(fs.readFileSync(path.join(root, "firebase.json"), "utf8"));
  assert.equal(firebaseJson.hosting.public, "hosting");
  assert.equal(firebaseJson.hosting.cleanUrls, true);
});

test("politikadaki saklama süreleri backend sabitleriyle AYNI", () => {
  assert.match(policy, new RegExp(`${days("USAGE_TTL_DAYS")} gün sonra otomatik silinir`), "günlük sayaç süresi");
  assert.match(policy, new RegExp(`${days("REPORT_TTL_DAYS")} gün sonra otomatik silinir`), "bildirim süresi");
});

test("uygulamada PDF indirme varken politika ve veri silme sayfası onu anlatır", () => {
  const exporter = path.join(root, "..", "frontend", "lib", "services", "story_pdf_export.dart");
  if (!fs.existsSync(exporter)) return;
  const deletion = fs.readFileSync(path.join(root, "hosting", "veri-silme.html"), "utf8");
  // PDF telefonda hazırlanır, hiçbir yere gönderilmez; ebeveynin seçtiği yerde, uygulamadan bağımsız durur.
  assert.match(policy, /PDF olarak indirilen masallar/);
  assert.match(policy, /PDF telefonunuzda\s+hazırlanır/);
  assert.match(policy, /bize ya da başka bir hizmete\s+gönderilmez/);
  assert.match(policy, /masalı ya da uygulamayı\s+silmek onu silmez/);
  assert.match(deletion, /PDF olarak indirilen masallar/);
  assert.match(deletion, /silmek bu dosyaları silmez/);
});

test("politika çocuğun adının gönderilmediğini ve bildirimlerden çıkarıldığını söyler", () => {
  assert.match(policy, /adı bize ve yapay zekâ hizmetine hiç gönderilmez/);
  assert.match(policy, /Çocuğun adı gönderilmez/);
  assert.match(policy, /çocuğun adı çıkarılarak/);
});

test("politika masal haklarını ve satın almaları gerçeğe uygun anlatır (süreler ledger.js ile AYNI)", () => {
  const ledgerSource = fs.readFileSync(path.join(__dirname, "..", "ledger.js"), "utf8");
  const ledgerDays = (name) => Number(ledgerSource.match(new RegExp("const " + name + " = ([0-9]+);"))[1]);
  assert.equal(ledgerDays("ACCOUNT_RETENTION_DAYS"), 730, "politika '2 yıl' diyor; değişirse metni güncelle");
  assert.equal(ledgerDays("PURCHASE_RETENTION_DAYS"), 730);
  assert.equal(ledgerDays("LEDGER_RETENTION_DAYS"), 730);
  assert.match(policy, /2 yıl kullanılmazsa otomatik silinir/);
  assert.match(policy, new RegExp(`eşleşme ${ledgerDays("BINDING_RETENTION_DAYS")} gün sonra otomatik silinir`));
  assert.match(policy, /Android ID/);
  assert.match(policy, /geri döndürülemez biçimde/);
  assert.match(policy, /Google Play/);
  assert.match(policy, /kart bilgileri(niz)? bize gelmez/);
  assert.match(policy, /3 ücretsiz masal/);
});

test("backend resim servisini kullanabildiği sürece politika ve koşullar resimli masalı açıklar", () => {
  const images = fs.readFileSync(path.join(__dirname, "..", "images.js"), "utf8");
  assert.match(images, /https:\/\/fal\.run\//, "resim servisi değişirse politika, koşullar ve uygulama metinleri de güncellenmeli");
  assert.match(policy, /fal\.ai \(Features &amp; Labels Inc\., ABD\)/);
  // Resim veri olarak sunucuya döner (sync_mode) ve sunucu telefona iletir: bağlantı yok, telefon
  // fal.ai'ye bağlanmaz. Bu kod değişirse metin de değişmeli.
  assert.match(images, /sync_mode: true/);
  assert.match(policy, /herkese açık bir resim bağlantısı\s+oluşturulmaz/);
  assert.match(policy, /Telefonunuz resim hizmetine bağlanmaz/);
  // Resimler sayfa sayfa istenir: telefon mühürlü tarif paketini ve 1. resmi sunucuya geri gönderir.
  assert.match(source, /exports\.drawStoryPage = onCall\(/);
  assert.match(policy, /ilk resmi sunucumuza geri\s+gönderir/);
  assert.match(policy, /sahne tariflerini sunucumuz\s+saklamaz/);
  assert.doesNotMatch(policy, /doğrudan fal\.ai sunucularından indirir|adresini bilen herkesin/);
  // İstek saklanmasın başlığının etkisi canlıda doğrulanmadı: metin saklama süresini kısaltarak yazamaz.
  assert.match(policy, /varsayılan olarak 90 güne kadar saklayabilir/);
});

test("masal isteği kaydı ve yeniden teslim kuralı metinlerde backend ile AYNI", () => {
  const { REQUEST_RETENTION_DAYS, MAX_FREE_REDELIVERIES } = require("../ledger");
  assert.match(policy, /Masal isteği kaydı[^<]*hangi sayfanın resminin çizildiği[^<]*masal metni ve resim içermez/);
  assert.match(policy, new RegExp(`<td>${REQUEST_RETENTION_DAYS} gün sonra otomatik silinir</td>`));
  const terms = fs.readFileSync(path.join(root, "hosting", "kullanim-kosullari.html"), "utf8");
  assert.match(terms, /resimler de bir yapay zekâ hizmeti tarafından\s+çizilir/);
  assert.match(terms, /resimlerden biri bile çizilemezse[\s\S]{0,260}hak geri verilir/);
  assert.match(terms, new RegExp(`${REQUEST_RETENTION_DAYS} gün içinde[\\s\\S]{0,160}hak yeniden\\s+düşülmez`));
  assert.match(terms, new RegExp(`en çok ${MAX_FREE_REDELIVERIES} kez`));
  assert.doesNotMatch(terms, /uygulamadan çıkarsanız masal kaybolur/);
  assert.match(terms, new RegExp(`Resimler masal açıldıktan sonra[\\s\\S]{0,260}${REQUEST_RETENTION_DAYS} gün içinde`));
});

test("bildirimde resimlerin de gönderildiği ve aynı sürede silindiği yazıyor", () => {
  assert.match(source, /reports\/\$\{report\.id\}\/images\//);
  assert.match(policy, /Bildirdiğiniz masal: başlığı ve metni \(çocuğun adı çıkarılarak\), varsa resimleri/);
});

test("politika gerçek sağlayıcıları ve bölgeyi söyler", () => {
  assert.match(policy, /Anthropic/);
  assert.match(policy, /Türkiye dışındaki/);
  assert.match(policy, /Belçika/, "Firestore/Functions bölgesi europe-west1 (Belçika)");
  assert.match(source, /region: "europe-west1"/, "bölge değişirse politikadaki ülke de değişmeli");
});
