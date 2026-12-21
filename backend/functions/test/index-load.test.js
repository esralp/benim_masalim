// index.js'i Firebase'in sahteleriyle yükler: tanımsız bir ad (ör. içe aktarılmayı unutulmuş bir sınıf)
// canlıda ancak o fonksiyon çağrılınca patlar; burada test sırasında yakalanır.
const test = require("node:test");
const assert = require("node:assert/strict");
const Module = require("node:module");

class FakeHttpsError extends Error {
  constructor(code, message, details) {
    super(message);
    this.code = code;
    this.details = details;
  }
}

function loadIndex() {
  const reports = [];
  const db = {
    doc: (path) => ({ path }),
    collection: (name) => ({
      add: async (data) => {
        reports.push({ name, data });
        return { id: "rapor-1" };
      },
    }),
    runTransaction: async (fn) => fn({ get: async () => ({ exists: false, get: () => 0 }), set: () => {} }),
  };
  const fakes = {
    "firebase-functions/v2/https": {
      onCall: (opts, handler) => handler ?? opts,
      onRequest: (opts, handler) => handler ?? opts,
      HttpsError: FakeHttpsError,
    },
    "firebase-functions/v2/scheduler": { onSchedule: (opts, handler) => handler ?? opts },
    "firebase-functions/params": { defineSecret: (name) => ({ name, value: () => "test-gizli-anahtar-0123456789" }) },
    "firebase-functions/v2": { setGlobalOptions: () => {} },
    "firebase-functions/logger": { info() {}, warn() {}, error() {} },
    "firebase-admin/app": { initializeApp: () => {} },
    "firebase-admin/firestore": {
      getFirestore: () => db,
      Timestamp: { fromMillis: (ms) => ({ ms }) },
      FieldValue: { serverTimestamp: () => "SUNUCU_ZAMANI" },
    },
    "@anthropic-ai/sdk": { Anthropic: class {} },
  };
  const originalLoad = Module._load;
  Module._load = function (request, ...rest) {
    if (Object.prototype.hasOwnProperty.call(fakes, request)) return fakes[request];
    return originalLoad.call(this, request, ...rest);
  };
  try {
    for (const key of Object.keys(require.cache)) {
      if (!key.includes("node_modules")) delete require.cache[key];
    }
    return { index: require("../index.js"), reports };
  } finally {
    Module._load = originalLoad;
  }
}

test("index.js yüklenir ve bütün fonksiyonlar dışa aktarılır", () => {
  const { index } = loadIndex();
  for (const name of ["generateStory", "drawStoryPage", "reportStory", "getCredits", "redeemPurchase", "syncVoidedPurchases"]) {
    assert.equal(typeof index[name], "function", name);
  }
});

test("masal bildirme çalışır: kayıt 'reports'a sunucu zamanı ve silinme tarihiyle yazılır", async () => {
  const { index, reports } = loadIndex();
  const result = await index.reportStory({
    auth: { uid: "kullanici-1" },
    data: { title: "Başlık", reason: "neden", pages: ["Birinci sayfa", "", "Üçüncü sayfa"] },
  });
  assert.deepEqual(result, { ok: true });
  assert.equal(reports.length, 1);
  assert.equal(reports[0].name, "reports");
  assert.equal(reports[0].data.createdAt, "SUNUCU_ZAMANI");
  assert.deepEqual(reports[0].data.pages, ["Birinci sayfa", "Üçüncü sayfa"]);
  assert.ok(reports[0].data.expireAt.ms > Date.now());
});

test("masal bildirme: oturumsuz istek ve boş masal reddedilir", async () => {
  const { index } = loadIndex();
  await assert.rejects(index.reportStory({ data: { pages: ["a"] } }), (e) => e.code === "unauthenticated");
  await assert.rejects(index.reportStory({ auth: { uid: "u" }, data: { pages: [] } }), (e) => e.code === "invalid-argument");
});
