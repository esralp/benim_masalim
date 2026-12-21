// Kullanım Koşulları ve Gizlilik Politikası: metinler uygulamanın gerçek davranışıyla AYNI kalsın.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { WELCOME_CREDITS, PRODUCTS } = require("../credits");

const hosting = path.join(__dirname, "..", "..", "hosting");
const terms = fs.readFileSync(path.join(hosting, "kullanim-kosullari.html"), "utf8");
const policy = fs.readFileSync(path.join(hosting, "gizlilik.html"), "utf8");

const PRIVACY_URL = "https://seninmasalin.web.app/gizlilik";
const TERMS_URL = "https://seninmasalin.web.app/kullanim-kosullari";
const ADDRESS = "Orhan Gazi Mahallesi 1683. Sokak No:14A D:22";

test("koşullar masal hakkı kurallarını backend ile aynı anlatır", () => {
  assert.equal(WELCOME_CREDITS, 3, "metin '3 ücretsiz masal' diyor; değişirse metni güncelle");
  assert.match(terms, /3 ücretsiz masal/);
  assert.match(terms, /her ay 1 ücretsiz masal/);
  assert.match(terms, /sonraki aya devretmez/);
  assert.match(terms, /hediyeyi yenilemez/);
  assert.match(terms, /kullanılan hak otomatik olarak geri verilir/);
  assert.match(terms, /her masal için 1 hak kullanılır/);
  assert.deepEqual(Object.values(PRODUCTS), [1, 5, 10, 30], "paketler 1, 5, 10 ve 30 masal; metin yalnızca 'her masal için 1 hak' diyor");
});

test("koşullar hakların cihaza bağlı olduğunu ve her durumda ne olacağını açıkça söyler", () => {
  // Hesap = HMAC(Android cihaz kimliği): uygulama/cihaz imzası + Android kullanıcısı + cihaz başına (identity.js).
  // Yeniden yükleme ve Google hesabı değiştirme kimliği değiştirmez; fabrika ayarı, yeni cihaz ve ayrı kullanıcı alanı değiştirir.
  assert.match(terms, /Google hesabınıza değil/);
  assert.match(terms, /silip aynı cihaza yeniden yüklerseniz ya da Google Play'de başka bir hesaba geçerseniz haklarınız aynen durur/);
  assert.match(terms, /fabrika ayarlarına/);
  assert.match(terms, /yeni bir cihaza geçerseniz/);
  assert.match(terms, /ayrı bir kullanıcı\s+alanında/);
  assert.match(terms, /sipariş numaranızla/);
  assert.match(terms, /Hoş geldin hediyesi ve aylık ücretsiz haklar cihaza özeldir, taşınmaz/);
});

test("iPhone: koşullar App Store'u, Apple iadesini ve hakların cihaza bağlı olduğunu söyler", () => {
  // iOS'ta hesap = HMAC(Anahtar Zinciri'ndeki "yalnızca bu cihaz" kimliği): yeniden yükleme ve Apple hesabı
  // değiştirme kimliği değiştirmez; iPhone'u sıfırlamak ve yeni iPhone değiştirir (identity.js, AppDelegate.swift).
  assert.match(terms, /Google Play'de ve App Store'da Türkiye'de sunulan/);
  assert.match(terms, /Apple\s+hesabınıza değil, cihaza bağlıdır/);
  assert.match(terms, /Android ve iPhone hakları birbirinden ayrıdır/);
  assert.match(terms, /App Store'da başka bir Apple hesabına geçmek haklarınızı değiştirmez/);
  assert.match(terms, /reportaproblem\.apple\.com/);
});

test("Android yedeği: YALNIZCA masallar ve profiller yedeklenir; metinler bunu doğru anlatır", () => {
  const main = path.join(__dirname, "..", "..", "..", "frontend", "android", "app", "src", "main");
  const lib = path.join(__dirname, "..", "..", "..", "frontend", "lib");
  const manifest = fs.readFileSync(path.join(main, "AndroidManifest.xml"), "utf8");
  assert.match(manifest, /android:allowBackup="true"/);
  assert.match(manifest, /android:fullBackupContent="@xml\/backup_rules"/);
  assert.match(manifest, /android:dataExtractionRules="@xml\/data_extraction_rules"/);

  // Kurallardaki yollar uygulamanın gerçekte yazdığı dosyalarla aynı olmalı (yoksa sessizce hiçbir şey yedeklenmez).
  const stories = fs.readFileSync(path.join(lib, "presentation", "screens", "saved_stories.dart"), "utf8");
  assert.match(stories, /_fileName = 'saved_stories\.json'/);
  const images = fs.readFileSync(path.join(lib, "services", "flutter_story_service.dart"), "utf8");
  assert.match(images, /\/story_images'/);

  const includes = (xml) => [...xml.matchAll(/<include domain="([^"]+)" path="([^"]+)"/g)].map((m) => `${m[1]}:${m[2]}`);
  const rules = fs.readFileSync(path.join(main, "res", "xml", "data_extraction_rules.xml"), "utf8");
  const cloud = rules.slice(rules.indexOf("<cloud-backup>"), rules.indexOf("</cloud-backup>"));
  const transfer = rules.slice(rules.indexOf("<device-transfer>"), rules.indexOf("</device-transfer>"));
  const userData = ["root:app_flutter/saved_stories.json", "sharedpref:FlutterSharedPreferences.xml"];
  assert.deepEqual(includes(cloud), userData, "bulut yedeğinde yalnızca masallar ve profiller (resimler 25 MB sınırını aşabilir)");
  assert.deepEqual(includes(transfer).sort(), [...userData, "root:app_flutter/story_images/"].sort());
  const legacy = fs.readFileSync(path.join(main, "res", "xml", "backup_rules.xml"), "utf8");
  assert.deepEqual(includes(legacy), userData);
  assert.doesNotMatch(rules + legacy, /exclude|domain="file"|domain="database"/, "Firebase dosyaları yedeğe girmemeli");

  assert.match(policy, /sizin Google hesabınızdaki telefon\s+yedeğine/);
  assert.match(policy, /biz bu yedeğe erişemeyiz/);
  assert.match(policy, /son yedekten sonra kaydedilenler geri gelmeyebilir/);
  assert.match(terms, /bizde kopyaları yoktur/);
  assert.match(terms, /son yedekten\s+sonra kaydedilen masallar ve yedekleme kapalıyken kaydedilenler geri gelmeyebilir/);
  assert.doesNotMatch(policy + terms, /yedeklerine \(Google Drive\) eklenmez|telefondan hiç çıkmaz|adı telefondan çıkmaz/);
});

test("koşullar ödeme, cayma hakkı istisnası ve iade yolunu söyler", () => {
  assert.match(terms, /Google Play/);
  assert.match(terms, /Mesafeli Sözleşmeler\s+Yönetmeliği/);
  assert.match(terms, /cayma hakkı kullanılamaz/);
  assert.match(terms, /İade talepleri Google Play/);
  assert.match(terms, /6502 sayılı/);
  assert.match(terms, /tüketici hakem heyetlerine/);
});

test("iki metin de hizmet sağlayıcının kimliğini ve adresini taşır, birbirine bağlantı verir", () => {
  for (const [name, html] of [["koşullar", terms], ["politika", policy]]) {
    assert.match(html, /Albatix Software/, name);
    assert.match(html, /Batuhan Özyildirim şahıs işletmesi/, name);
    assert.ok(html.includes(ADDRESS), `${name}: adres`);
    assert.match(html, /developer@albatixsoft\.com/, name);
  }
  assert.ok(terms.includes(PRIVACY_URL), "koşullar gizlilik politikasına bağlanmalı");
  assert.ok(policy.includes(TERMS_URL), "politika kullanım koşullarına bağlanmalı");
});

test("politika: açık rızaya dayanılmaz; hukuki sebepler KVKK m.5/2-c ve m.5/2-f; başvuru 30 gün", () => {
  assert.doesNotMatch(policy, /onayına dayanır/);
  assert.match(policy, /Açık rızanıza dayanan bir işleme faaliyetimiz yoktur/);
  assert.match(policy, /m\.5\/2-c/);
  assert.match(policy, /m\.5\/2-f/);
  assert.match(policy, /30 gün içinde/);
  assert.match(policy, /aydınlatma metnidir/);
});

test("politika Google ile yapılmamış bir sözleşmeyi beyan etmez (Türkiye standart sözleşmesi henüz imzalanmadı)", () => {
  // Google, KVKK standart sözleşmesini imzalarsa bu test ve politikadaki aktarım cümlesi birlikte güncellenir
  // (bkz. docs/hukuki-inceleme-notlari.md). O zamana kadar politika yalnızca gerçekte var olanı söyler.
  assert.doesNotMatch(policy, /standart sözleşme/i);
  assert.match(policy, /Cloud Data Processing Addendum/);
});

test("metinlerde artık var olmayan yetişkin sorusundan söz edilmez", () => {
  for (const html of [terms, policy]) {
    assert.doesNotMatch(html, /yetişkin sorusu/);
  }
});

test("Firebase Hosting klasöründe yalnızca yayınlanacak HTML sayfaları var (betik ya da gizli dosya sızmasın)", () => {
  const files = fs.readdirSync(hosting);
  assert.deepEqual(files.filter((f) => !f.endsWith(".html")), []);
});

test("adresler tek yerden: uygulama, metinler ve Firebase Hosting aynı 'seninmasalin' sitesini gösterir", () => {
  const firebase = JSON.parse(fs.readFileSync(path.join(hosting, "..", "firebase.json"), "utf8"));
  assert.equal(firebase.hosting.site, "seninmasalin");
  assert.equal(firebase.hosting.public, "hosting");
  assert.equal(firebase.hosting.cleanUrls, true, "/gizlilik adresi gizlilik.html'i açar");
  for (const url of [PRIVACY_URL, TERMS_URL]) {
    const page = new URL(url);
    assert.equal(page.host, `${firebase.hosting.site}.web.app`);
    assert.ok(fs.existsSync(path.join(hosting, `${page.pathname.slice(1)}.html`)), `${url} için sayfa yok`);
  }

  const about = fs.readFileSync(path.join(hosting, "..", "..", "frontend", "lib", "presentation", "screens", "about_screen.dart"), "utf8");
  assert.ok(about.includes(`kPrivacyPolicyUrl = '${PRIVACY_URL}'`), "uygulamadaki gizlilik adresi");
  assert.ok(about.includes(`kTermsUrl = '${TERMS_URL}'`), "uygulamadaki koşullar adresi");

  const deletionUrl = "https://seninmasalin.web.app/veri-silme";
  assert.ok(about.includes(`kDataDeletionUrl = '${deletionUrl}'`), "uygulamadaki veri silme adresi");
  assert.ok(fs.existsSync(path.join(hosting, "veri-silme.html")));

  const index = fs.readFileSync(path.join(hosting, "index.html"), "utf8");
  for (const href of ["/gizlilik", "/kullanim-kosullari", "/veri-silme"]) {
    assert.ok(index.includes(`href="${href}"`), `giriş sayfası ${href} sayfasına bağlanır`);
  }
  for (const html of [terms, policy, index]) assert.doesNotMatch(html, /claude\.ai\/artifact/, "eski adres kalmamalı");
});

test("veri silme sayfası (Play Veri güvenliği şartı): uygulama ve geliştirici adı, adımlar, süreler politikayla AYNI", () => {
  const page = fs.readFileSync(path.join(hosting, "veri-silme.html"), "utf8");
  for (const must of ["Senin Masalın", "Albatix Software", "developer@albatixsoft.com", "uzun basın", "Veri silme talebi", "30 gün içinde"]) {
    assert.ok(page.includes(must), must);
  }
  const ledger = fs.readFileSync(path.join(__dirname, "..", "ledger.js"), "utf8");
  const index = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");
  const days = (src, name) => Number(src.match(new RegExp("const " + name + " = ([0-9_]+);"))[1].replace(/_/g, ""));
  assert.equal(days(ledger, "ACCOUNT_RETENTION_DAYS"), 730);
  assert.equal(days(ledger, "LEDGER_RETENTION_DAYS"), 730);
  assert.equal(days(ledger, "PURCHASE_RETENTION_DAYS"), 730);
  assert.match(page, /2 yıl/);
  assert.match(page, new RegExp(`${days(ledger, "BINDING_RETENTION_DAYS")} gün sonra silinir`));
  assert.match(page, new RegExp(`${days(index, "USAGE_TTL_DAYS")} gün sonra silinir`));
  assert.match(page, new RegExp(`${days(index, "REPORT_TTL_DAYS")} gün sonra silinir`));
  assert.match(page, new RegExp(`Masal isteği kaydı[^\n]*${days(ledger, "REQUEST_RETENTION_DAYS")} gün sonra silinir`));
  assert.ok(policy.includes("https://seninmasalin.web.app/veri-silme"), "gizlilik politikası veri silme sayfasına bağlanır");
});
