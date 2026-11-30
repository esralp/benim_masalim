// Tek sayfa resmi: gerçek ağ olmadan (sahte fetch).
const test = require("node:test");
const assert = require("node:assert/strict");
const { PAGE_BUDGET_MS, drawPageImage } = require("../images");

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
  assert.equal(fal.calls[0].url, "https://fal.run/fal-ai/flux-pro/kontext/text-to-image");
  assert.match(fal.calls[0].body.prompt, /a girl\. in a forest/);
  assert.equal(fal.calls[1].url, "https://fal.run/fal-ai/flux-pro/kontext");
  assert.equal(fal.calls[1].body.image_url, IMAGE);
});

test("her istek: bağlantı yayımlanmaz (sync_mode), en sıkı güvenlik filtresi, istek saklanmasın başlığı", async () => {
  const fal = fakeFal();
  await draw(fal);
  await draw(fal, { reference: IMAGE });
  for (const { body, options } of fal.calls) {
    assert.equal(body.sync_mode, true);
    assert.equal(body.safety_tolerance, "1");
    assert.equal(body.output_format, "jpeg");
    assert.equal(options.headers["X-Fal-Store-IO"], "0");
  }
});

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
