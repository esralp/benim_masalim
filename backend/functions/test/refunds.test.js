// İade eşitleme (refunds.js): zamanlanmış kontrol ve masal hakkı harcanmadan hemen önceki kontrol. Gerçek ağ ve
// veritabanı yok; ledger ve Google istemcisi sahte.
const test = require("node:test");
const assert = require("node:assert/strict");
const { createRefundSync } = require("../refunds");

const DAY_MS = 24 * 60 * 60 * 1000;

function setup({ needs = true, list = async () => [], apply, windowMs, minGapMs = 20_000, maxWaitMs = 4_000 } = {}) {
  let nowMs = 1_000_000_000_000;
  const logs = [];
  const calls = { list: [], apply: 0, needs: [] };
  const ledger = {
    needsRefundCheck: async (accountId) => {
      calls.needs.push(accountId);
      return typeof needs === "function" ? needs(accountId) : needs;
    },
    applyVoidedPurchases: async (voided, hashToken, stats) => {
      calls.apply++;
      if (apply) return apply(voided, hashToken, stats);
      stats.removed = 0;
      stats.owed = 0;
      return voided.length;
    },
  };
  const play = {
    listVoidedPurchases: async (since) => {
      calls.list.push(since);
      return list(since);
    },
  };
  const logger = {
    info: (message, data) => logs.push({ level: "info", message, data }),
    warn: (message, data) => logs.push({ level: "warn", message, data }),
    error: (message, data) => logs.push({ level: "error", message, data }),
  };
  const refunds = createRefundSync({ ledger, play, hashToken: (t) => `h:${t}`, logger, now: () => nowMs, windowMs, minGapMs, maxWaitMs });
  return { refunds, calls, logs, advance: (ms) => (nowMs += ms), now: () => nowMs };
}

test("zamanlanmış kontrol: son 3 günün listesini okur ve sonucu günlüğe yazar", async () => {
  const s = setup({ list: async () => [{ purchaseToken: "a" }, { purchaseToken: "b" }] });
  await s.refunds.runScheduled();
  assert.deepEqual(s.calls.list, [s.now() - 3 * DAY_MS]);
  const info = s.logs.find((l) => l.message === "İadeler kontrol edildi");
  assert.deepEqual(info.data, { seen: 2, applied: 2, source: "schedule" });
});

test("zamanlanmış kontrol: Google hata verirse fırlatmaz, hatayı günlüğe yazar", async () => {
  const s = setup({ list: async () => Promise.reject(Object.assign(new Error("ağ yok"), { kind: "transient", status: 503 })) });
  await s.refunds.runScheduled();
  const err = s.logs.find((l) => l.level === "error");
  assert.equal(err.message, "İadeler kontrol edilemedi");
  assert.deepEqual(err.data, { kind: "transient", status: 503, message: "ağ yok" });
});

test("harcanmış hakkı iade edilen satın alma günlüğe UYARI düşürür (geri alınamayan hak ve yazılan borç)", async () => {
  const s = setup({
    list: async () => [{ purchaseToken: "a" }],
    apply: async (voided, hash, stats) => {
      stats.removed = 1;
      stats.unrecovered = 4;
      stats.owed = 0;
      return 1;
    },
  });
  await s.refunds.runScheduled();
  const warn = s.logs.find((l) => l.level === "warn");
  assert.ok(warn, "uyarı yok");
  assert.deepEqual(warn.data, { unrecoveredCredits: 4, removedCredits: 1, debtWritten: 0, source: "schedule" });
});

test("harcama öncesi: kontrol gerekmiyorsa (ücretsiz hak sırada ya da satın alma eski) Google'a hiç sorulmaz", async () => {
  const s = setup({ needs: false });
  await s.refunds.beforeSpend("hesap-1");
  assert.deepEqual(s.calls.needs, ["hesap-1"]);
  assert.equal(s.calls.list.length, 0);
});

test("harcama öncesi: kontrol gerekiyorsa liste hemen okunur ve iade uygulanır; masalı beklemeye almaz", async () => {
  const s = setup({ list: async () => [{ purchaseToken: "a" }] });
  await s.refunds.beforeSpend("hesap-1");
  assert.equal(s.calls.list.length, 1);
  assert.equal(s.calls.apply, 1);
  assert.equal(s.logs.find((l) => l.message === "İadeler kontrol edildi").data.source, "spend");
});

test("harcama öncesi: aynı anda gelen istekler TEK kontrolü paylaşır ve hepsi sonucu bekler", async () => {
  let release;
  const gate = new Promise((resolve) => (release = resolve));
  const s = setup({ list: async () => gate.then(() => [{ purchaseToken: "a" }]) });
  const done = [];
  const waits = ["x", "y", "z"].map((id) => s.refunds.beforeSpend(id).then(() => done.push(id)));
  await new Promise((r) => setImmediate(r));
  assert.deepEqual(done, [], "kontrol bitmeden hiçbiri ilerlememeli");
  release();
  await Promise.all(waits);
  assert.equal(s.calls.list.length, 1, "Google'a tek çağrı");
  assert.equal(s.calls.apply, 1);
  assert.deepEqual(done.sort(), ["x", "y", "z"]);
});

test("harcama öncesi: kısa süre önce kontrol yapıldıysa yenisi başlamaz; süre dolunca yine çalışır (kota koruması)", async () => {
  const s = setup({ minGapMs: 20_000 });
  await s.refunds.beforeSpend("a");
  s.advance(5_000);
  await s.refunds.beforeSpend("b");
  assert.equal(s.calls.list.length, 1, "5 sn önce kontrol yapıldı");
  s.advance(16_000);
  await s.refunds.beforeSpend("c");
  assert.equal(s.calls.list.length, 2, "21 sn geçti");
});

test("harcama öncesi: Google hata verirse masal ENGELLENMEZ (hata fırlatmaz, günlüğe yazar)", async () => {
  const s = setup({ list: async () => Promise.reject(Object.assign(new Error("kota"), { kind: "transient", status: 429 })) });
  await s.refunds.beforeSpend("a"); // fırlatmamalı
  const err = s.logs.find((l) => l.level === "error");
  assert.equal(err.message, "Harcama öncesi iade kontrolü yapılamadı");
  assert.equal(err.data.status, 429);
});

test("harcama öncesi: hesap kontrolü bile hata verirse masal engellenmez", async () => {
  const s = setup({ needs: () => Promise.reject(new Error("veritabanı yok")) });
  await s.refunds.beforeSpend("a");
  assert.equal(s.logs.find((l) => l.level === "error").message, "Harcama öncesi iade kontrolü yapılamadı");
  assert.equal(s.calls.list.length, 0);
});

test("harcama öncesi: Google çok yavaşsa en fazla maxWaitMs beklenir, sonra masal yazılır; kontrol arkada sürer", async () => {
  let finish;
  const slow = new Promise((resolve) => (finish = () => resolve([])));
  const s = setup({ list: async () => slow, maxWaitMs: 30 });
  const started = Date.now();
  await s.refunds.beforeSpend("a");
  assert.ok(Date.now() - started < 1000, "uzun beklemedi");
  assert.equal(s.calls.list.length, 1);
  finish();
  await new Promise((r) => setImmediate(r));
});

test("log güvenliği: günlüklere satın alma jetonu, hesap numarası ya da cihaz kimliği yazılmaz", async () => {
  const s = setup({ list: async () => [{ purchaseToken: "GIZLI-JETON-123456" }] });
  await s.refunds.beforeSpend("GIZLI-HESAP-123");
  await s.refunds.runScheduled();
  const text = JSON.stringify(s.logs);
  assert.ok(!text.includes("GIZLI-JETON-123456") && !text.includes("GIZLI-HESAP-123"), text);
});
