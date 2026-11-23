// Kullanım Koşulları ve Gizlilik Politikası: metinler uygulamanın gerçek davranışıyla AYNI kalsın.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { WELCOME_CREDITS, PRODUCTS } = require("../credits");

const hosting = path.join(__dirname, "..", "..", "hosting");
const terms = fs.readFileSync(path.join(hosting, "kullanim-kosullari.html"), "utf8");
const policy = fs.readFileSync(path.join(hosting, "gizlilik.html"), "utf8");

const PRIVACY_URL = "https://claude.ai/artifact/TSLFLGZ1CG91gMbEvqhqyx";
const TERMS_URL = "https://claude.ai/artifact/PVVrY6KGAspbxD8kpQhYtb";
const ADDRESS = "Orhan Gazi Mahallesi 1683. Sokak No:14A D:22";

test("koşullar masal hakkı kurallarını backend ile aynı anlatır", () => {
  assert.equal(WELCOME_CREDITS, 3, "metin '3 ücretsiz masal' diyor; değişirse metni güncelle");
  assert.match(terms, /3 ücretsiz masal/);
  assert.match(terms, /her ay 1 ücretsiz masal/);
  assert.match(terms, /sonraki aya devretmez/);
  assert.match(terms, /hediyeyi yenilemez/);
  assert.match(terms, /kullanılan hak otomatik olarak geri verilir/);
  assert.deepEqual(Object.values(PRODUCTS), [1], "her ürün 1 masal hakkı; metin 'her masal için 1 hak' diyor");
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
