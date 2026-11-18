const test = require("node:test");
const assert = require("node:assert/strict");
const { fetchWithRetry } = require("../retry");

const fast = { delayMs: 1, timeoutMs: 1000 };

/** Sırayla verilen yanıtları dönen sahte fetch. Sayıyı da tutar. */
function fakeFetch(...responses) {
  const impl = async () => {
    impl.calls++;
    const next = responses.shift();
    if (next instanceof Error) throw next;
    return next;
  };
  impl.calls = 0;
  return impl;
}
const ok = () => ({ ok: true, status: 200, text: async () => "" });
const fail = (status, body = "hata") => ({ ok: false, status, text: async () => body });

test("başarılı yanıt ilk denemede döner", async () => {
  const f = fakeFetch(ok());
  const res = await fetchWithRetry("u", {}, { ...fast, fetchImpl: f });
  assert.equal(res.ok, true);
  assert.equal(f.calls, 1);
});

test("5xx geçici sayılır: bir kez tekrar denenir ve düzelirse başarılı olur", async () => {
  const f = fakeFetch(fail(503), ok());
  const res = await fetchWithRetry("u", {}, { ...fast, fetchImpl: f });
  assert.equal(res.ok, true);
  assert.equal(f.calls, 2);
});

test("429 ve 408 de geçici sayılır", async () => {
  for (const status of [429, 408]) {
    const f = fakeFetch(fail(status), ok());
    await fetchWithRetry("u", {}, { ...fast, fetchImpl: f });
    assert.equal(f.calls, 2, `HTTP ${status}`);
  }
});

test("kalıcı hatalar (401, 402, 422) TEKRAR DENENMEZ", async () => {
  for (const status of [401, 402, 422]) {
    const f = fakeFetch(fail(status, "kalıcı"), ok());
    await assert.rejects(fetchWithRetry("u", {}, { ...fast, fetchImpl: f }), /HTTP \d+: kalıcı/);
    assert.equal(f.calls, 1, `HTTP ${status} tekrar denendi`);
  }
});

test("geçici hata sürerse deneme sayısı aşılmaz (toplam 2 istek)", async () => {
  const f = fakeFetch(fail(500), fail(500), ok());
  await assert.rejects(fetchWithRetry("u", {}, { ...fast, fetchImpl: f }), /HTTP 500/);
  assert.equal(f.calls, 2);
});

test("ağ hatası geçici sayılır", async () => {
  const f = fakeFetch(new TypeError("fetch failed"), ok());
  const res = await fetchWithRetry("u", {}, { ...fast, fetchImpl: f });
  assert.equal(res.ok, true);
  assert.equal(f.calls, 2);
});

test("dışarıdan iptal edilince hemen bırakır, tekrar denemez", async () => {
  const controller = new AbortController();
  const impl = async (url, { signal }) => {
    impl.calls++;
    controller.abort(); // istek sürerken iptal geliyor
    signal.throwIfAborted();
    return ok();
  };
  impl.calls = 0;
  await assert.rejects(fetchWithRetry("u", {}, { ...fast, signal: controller.signal, fetchImpl: impl }));
  assert.equal(impl.calls, 1);
});

test("zaten iptal edilmiş sinyalle hiç istek atılmaz", async () => {
  const controller = new AbortController();
  controller.abort();
  const f = fakeFetch(ok());
  await assert.rejects(fetchWithRetry("u", {}, { ...fast, signal: controller.signal, fetchImpl: f }));
  assert.equal(f.calls, 0);
});

test("takılan istek deneme zaman aşımına uğrar ve (geçici sayıldığı için) tekrar denenir", async () => {
  let n = 0;
  const impl = (url, { signal }) => {
    n++;
    if (n === 1) {
      // 1. deneme asla cevap vermez; sadece sinyal iptal edilince reddeder.
      return new Promise((_, reject) => signal.addEventListener("abort", () => reject(signal.reason)));
    }
    return Promise.resolve(ok());
  };
  // AbortSignal.timeout zamanlayıcısı bilerek "unref" edilir (tek başına olay
  // döngüsünü canlı tutmaz). Gerçek fetch'te açık soket tutar; bu sahte
  // istekte tutan bir şey olmadığı için testte biz tutuyoruz.
  const keepAlive = setTimeout(() => {}, 5000);
  try {
    const res = await fetchWithRetry("u", {}, { delayMs: 1, timeoutMs: 30, fetchImpl: impl });
    assert.equal(res.ok, true);
    assert.equal(n, 2);
  } finally {
    clearTimeout(keepAlive);
  }
});
