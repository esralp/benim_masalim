// Tek sayfa resmi: gerçek ağ olmadan (sahte fetch).
const test = require("node:test");
const assert = require("node:assert/strict");
const { MODELS, PAGE_BUDGET_MS, drawPageImage } = require("../images");
const { IMAGE_MODEL } = require("../config");

const IMAGE = "data:image/jpeg;base64,/9j/4AAQSkZJRg==";

const ok = (body = { images: [{ url: IMAGE }], has_nsfw_concepts: [false] }) => ({
  ok: true,
  status: 200,
  json: async () => body,
  text: async () => "",
});
const fail = (status, text = "hata") => ({ ok: false, status, text: async () => text, json: async () => ({}) });
/** İptal edilene kadar cevap vermeyen istek. */
const hang = (options) =>
  new Promise((_, reject) => options.signal.addEventListener("abort", () => reject(options.signal.reason), { once: true }));
/** [ms] sonra başarılı cevap veren yavaş istek; arada iptal edilirse hata. */
const slow = (options, ms) =>
  new Promise((resolve, reject) => {
    const timer = setTimeout(() => resolve(ok()), ms);
    options.signal.addEventListener("abort", () => (clearTimeout(timer), reject(options.signal.reason)), { once: true });
  });

function fakeFal(answer = () => ok()) {
  const calls = [];
  const fetchImpl = async (url, options) => {
    calls.push({ url, options, body: JSON.parse(options.body) });
    return answer(calls.length, options);
  };
  return { fetchImpl, calls };
}

const draw = (fal, extra = {}) =>
  drawPageImage({ characterDescription: "a girl", scene: "in a forest", apiKey: "k", delayMs: 1, fetchImpl: fal.fetchImpl, ...extra });

test("1. sayfa sıfırdan çizilir; sonrakiler 1. resim VERİ olarak verilerek aynı kahramanla", async () => {
  const fal = fakeFal();
  assert.deepEqual(await draw(fal), { image: IMAGE });
  assert.deepEqual(await draw(fal, { reference: IMAGE }), { image: IMAGE });
  assert.equal(fal.calls[0].url, "https://fal.run/blackforestlabs/flux-3/klein/text-to-image");
  assert.match(fal.calls[0].body.prompt, /The child: a girl\. Scene: in a forest\./);
  assert.equal(fal.calls[0].body.image_urls, undefined);
  assert.equal(fal.calls[1].url, "https://fal.run/blackforestlabs/flux-3/klein/edit-image");
  assert.deepEqual(fal.calls[1].body.image_urls, [IMAGE]);
});

test("etkin model FLUX 3 Klein; yedekte FLUX 3.1 Fast ve Kontext pro (karar sırası)", () => {
  assert.equal(IMAGE_MODEL, "flux3-klein");
  assert.deepEqual(Object.keys(MODELS), ["flux3-klein", "flux31-fast", "kontext-pro"]);
});

// Her modelin kendi güvenlik ayarı ve referans alanı var; hiçbiri filtresiz çağrılmamalı.
for (const [model, safety, reference] of [
  ["flux3-klein", { enable_safety_checker: true }, { image_urls: [IMAGE] }],
  ["flux31-fast", { safety_tolerance: 0 }, { image_urls: [IMAGE] }],
  ["kontext-pro", { safety_tolerance: "1" }, { image_url: IMAGE }],
]) {
  test(`${model}: bağlantı yayımlanmaz, güvenlik filtresi en sıkı, istek saklanmasın başlığı`, async () => {
    const fal = fakeFal();
    await draw(fal, { model });
    await draw(fal, { model, reference: IMAGE });
    for (const { url, body, options } of fal.calls) {
      assert.ok(Object.values(MODELS[model]).includes(url), url);
      assert.equal(body.sync_mode, true);
      assert.equal(body.output_format, "jpeg");
      for (const [key, value] of Object.entries(safety)) assert.equal(body[key], value, key);
      assert.equal(options.headers["X-Fal-Store-IO"], "0");
    }
    for (const [key, value] of Object.entries(reference)) assert.deepEqual(fal.calls[1].body[key], value);
  });
}

test("yavaş ama çalışan istek yarıda KESİLMEZ ve yeniden başlatılmaz: tek deneme sürenin tamamını kullanır", async () => {
  const fal = fakeFal((n, options) => slow(options, 120));
  assert.deepEqual(await draw(fal, { budgetMs: 2000 }), { image: IMAGE });
  assert.equal(fal.calls.length, 1);
  assert.equal(PAGE_BUDGET_MS, 180_000, "sayfa başına 3 dakika (takılma sınırı)");
});

test("takılan istek sayfa sınırında 'timeout' olur; hata fırlatılmaz", async () => {
  const fal = fakeFal((n, options) => hang(options));
  assert.deepEqual(await draw(fal, { budgetMs: 60 }), { reason: "timeout" });
  assert.equal(fal.calls.length, 1);
});

test("geçici hata bir kez tekrar denenir; kalıcı hata denenmez ve 'unavailable'", async () => {
  const flaky = fakeFal((n) => (n === 1 ? fail(503) : ok()));
  assert.deepEqual(await draw(flaky), { image: IMAGE });
  assert.equal(flaky.calls.length, 2);
  const noCredit = fakeFal(() => fail(402));
  assert.deepEqual(await draw(noCredit), { reason: "unavailable" });
  assert.equal(noCredit.calls.length, 1);
});

test("uygunsuz işaretlenen resim GÖSTERİLMEZ; içerik politikası reddi de 'filtered'", async () => {
  assert.deepEqual(await draw(fakeFal(() => ok({ images: [{ url: IMAGE }], has_nsfw_concepts: [true] }))), { reason: "filtered" });
  assert.deepEqual(await draw(fakeFal(() => fail(422, '{"type":"content_policy_violation"}'))), { reason: "filtered" });
});

test("veri yerine bağlantı, başka tür ya da bozuk cevap kabul edilmez", async () => {
  for (const body of [
    { images: [{ url: "https://v3.fal.media/files/x.jpg" }] },
    { images: [{ url: "data:text/html;base64,AAAA" }] },
    { images: [{ url: "data:image/jpeg;base64,<script>" }] },
    { images: [{ url: "data:image/jpeg;base64," + "A".repeat(4_000_001) }] },
    { images: [] },
    {},
  ]) {
    assert.deepEqual(await draw(fakeFal(() => ok(body))), { reason: "unavailable" }, JSON.stringify(body).slice(0, 60));
  }
  const notJson = fakeFal(() => ({ ok: true, status: 200, json: async () => { throw new SyntaxError("bad"); } }));
  assert.deepEqual(await draw(notJson), { reason: "unavailable" });
});

const CAST = { characterDescription: "a girl with curly red hair.", companionDescription: "a tiny blue owl." };

test("karakter kartı: kahraman ve dost düz zeminde, sahne olmadan, referanssız ve kare çizilir", async () => {
  const fal = fakeFal();
  await draw(fal, { ...CAST, card: true, scene: null });
  const { url, body } = { url: fal.calls[0].url, body: fal.calls[0].body };
  assert.equal(url, "https://fal.run/blackforestlabs/flux-3/klein/text-to-image");
  assert.equal(body.image_size, "square_hd");
  assert.equal(body.image_urls, undefined);
  assert.match(body.prompt, /Character reference sheet/);
  assert.match(body.prompt, /two characters/);
  assert.match(body.prompt, /curly red hair/);
  assert.match(body.prompt, /tiny blue owl/);
  assert.match(body.prompt, /plain light cream background/);
  assert.doesNotMatch(body.prompt, /null|undefined|\.\./);
});

test("karakter kartı: dost tarifi yoksa yalnızca kahraman çizilir", async () => {
  const fal = fakeFal();
  await draw(fal, { characterDescription: "a girl", card: true, scene: null });
  assert.match(fal.calls[0].body.prompt, /one character/);
  assert.doesNotMatch(fal.calls[0].body.prompt, /companion/);
});

test("referanslı sayfa: yüz ve saç sabit, kıyafet yalnızca sahne gerektirirse değişir", async () => {
  const fal = fakeFal();
  await draw(fal, { ...CAST, companionPresent: true, reference: IMAGE });
  const prompt = fal.calls[0].body.prompt;
  assert.match(prompt, /exactly the same face, hairstyle, hair color, eye color, skin tone/);
  assert.match(prompt, /Keep the same outfit unless the scene calls for different clothing/);
  assert.match(prompt, /curly red hair/, "yazılı tarif de gider");
  assert.match(prompt, /tiny blue owl/);
  assert.match(prompt, /do not copy the reference's background/);
  assert.deepEqual(fal.calls[0].body.image_urls, [IMAGE]);
});

test("dostun olmadığı sayfada kartta durduğu için çizilmesin diye açıkça söylenir", async () => {
  const fal = fakeFal();
  await draw(fal, { ...CAST, companionPresent: false, reference: IMAGE });
  assert.match(fal.calls[0].body.prompt, /companion is not in this scene; do not draw it/);
  assert.doesNotMatch(fal.calls[0].body.prompt, /blue owl/);
});
