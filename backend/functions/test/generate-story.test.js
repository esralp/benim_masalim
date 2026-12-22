// generateStory'nin TAMAMI: sahte Claude, fal.ai ve veritabanıyla. Hak, günlük sayaç ve resim kuralları
// burada birlikte denenir.
const test = require("node:test");
const assert = require("node:assert/strict");
const Module = require("node:module");
const { accountIdFor, purchaseDocId } = require("../identity");

class FakeHttpsError extends Error {
  constructor(code, message, details) {
    super(message);
    this.code = code;
    this.details = details;
  }
}
class FakeApiError extends Error {
  constructor(status) {
    super(`HTTP ${status}`);
    this.status = status;
  }
}

const IMAGE = "data:image/jpeg;base64,/9j/4AAQSkZJRg==";
const SCENE_SECRET = "GIZLI-SAHNE-TARIFI";
const COMPANION = "a tiny blue owl";
const STORY_SECRET = "GIZLI-MASAL-METNI";

const claudeStory = () => ({
  stop_reason: "end_turn",
  content: [
    {
      type: "text",
      text: JSON.stringify({
        character_description: "a small girl",
        companion_description: COMPANION,
        pages: [1, 2, 3, 4].map((n) => ({
          companion_in_scene: n > 1,
          page: n,
          text: `${STORY_SECRET} ${n}. Güzel bir gün başladı ve herkes mutluydu.`,
          scene_prompt: `${SCENE_SECRET} ${n}`,
        })),
      }),
    },
  ],
});

function fakeDb() {
  const store = new Map();
  const ref = (path) => ({
    path,
    set: async (data) => store.set(path, data),
    get: async () => ({ exists: store.has(path), data: () => (store.has(path) ? structuredClone(store.get(path)) : undefined) }),
  });
  return {
    store,
    doc: ref,
    collection: (name) => ({
      add: async (data) => {
        const id = `${name}-${store.size}`;
        store.set(`${name}/${id}`, data);
        return { id };
      },
    }),
    async runTransaction(fn) {
      const writes = [];
      const tx = {
        get: async (r) => {
          const has = store.has(r.path);
          return {
            exists: has,
            data: () => (has ? structuredClone(store.get(r.path)) : undefined),
            get: (field) => store.get(r.path)?.[field],
          };
        },
        set: (r, data, opts) => writes.push({ path: r.path, data: structuredClone(data), merge: opts?.merge === true }),
      };
      const result = await fn(tx);
      for (const w of writes) {
        store.set(w.path, w.merge && store.has(w.path) ? { ...store.get(w.path), ...w.data } : w.data);
      }
      return result;
    },
  };
}

// App Store testleri için gerçek bir EC anahtarı (imza üretilebilsin; Apple'a hiç gidilmez).
const APPLE_TEST_KEY = require("node:crypto")
  .generateKeyPairSync("ec", { namedCurve: "P-256" })
  .privateKey.export({ type: "pkcs8", format: "pem" });

/**
 * index.js'i sahtelerle yükler. [claude] her çağrıda cevabı döner ya da hata fırlatır. [apple] App Store
 * API'sine giden her isteğe (url, init) cevap verir; verilmezse App Store'a istek gitmesi hatadır.
 * [play] Google Play istemcisinin sahtesi (iade kontrolü; verilmezse gerçek istemci yüklenir, ağa çıkılmaz).
 */
function load({ imagesEnabled = false, claude = claudeStory, fal = () => falOk(), apple = null, play = null } = {}) {
  const db = fakeDb();
  const logs = [];
  const falCalls = [];
  const appleCalls = [];
  let claudeCalls = 0;
  const claudeRequests = [];
  const log = (...args) => logs.push(JSON.stringify(args));
  class Anthropic {
    constructor() {
      this.beta = {
        messages: {
          create: async (body) => {
            claudeCalls++;
            claudeRequests.push(body);
            return claude(body);
          },
        },
      };
    }
  }
  Anthropic.APIError = FakeApiError;
  const realConfig = require("../config");
  const fakes = {
    "firebase-functions/v2/https": {
      onCall: (opts, handler) => handler ?? opts,
      onRequest: (opts, handler) => handler ?? opts,
      HttpsError: FakeHttpsError,
    },
    "firebase-functions/v2/scheduler": { onSchedule: (opts, handler) => handler ?? opts },
    "firebase-functions/params": {
      defineSecret: (name) => ({ name, value: () => (name === "APPLE_IAP_PRIVATE_KEY" ? APPLE_TEST_KEY : "test-gizli-anahtar-0123456789") }),
    },
    "firebase-functions/v2": { setGlobalOptions: () => {} },
    "firebase-functions/logger": { info: log, warn: log, error: log },
    "firebase-admin/app": { initializeApp: () => {} },
    "firebase-admin/firestore": {
      getFirestore: () => db,
      Timestamp: { fromMillis: (ms) => ({ ms }) },
      FieldValue: { serverTimestamp: () => "SUNUCU_ZAMANI" },
    },
    "@anthropic-ai/sdk": { Anthropic },
    "./config": { ...realConfig, IMAGES_ENABLED: imagesEnabled, APPLE_IAP_KEY_ID: "TESTKEY123", APPLE_IAP_ISSUER_ID: "issuer-0000" },
  };
  // Google Play istemcisi: verilmezse gerçek istemci yüklenir (bu testlerde ağa çıkmaz; yalnızca satın alınmış hak
  // harcanırken kullanılır).
  if (play) fakes["./play"] = { ...require("../play"), createPlayClient: () => play };
  const originalLoad = Module._load;
  Module._load = function (request, ...rest) {
    if (Object.prototype.hasOwnProperty.call(fakes, request)) return fakes[request];
    return originalLoad.call(this, request, ...rest);
  };
  let index;
  try {
    for (const key of Object.keys(require.cache)) {
      if (!key.includes("node_modules")) delete require.cache[key];
    }
    index = require("../index.js");
  } finally {
    Module._load = originalLoad;
  }
  const originalFetch = global.fetch;
  global.fetch = async (url, options) => {
    if (String(url).includes("api.storekit")) {
      appleCalls.push({ url: String(url), method: options.method });
      if (!apple) throw new Error("App Store'a beklenmeyen istek");
      return apple(String(url), options);
    }
    falCalls.push({ url, body: JSON.parse(options.body) });
    return fal(falCalls.length, url, options);
  };
  test.after(() => (global.fetch = originalFetch));

  const request = (data = {}) => ({
    auth: { uid: "uid-1" },
    data: {
      deviceId: "a1b2c3d4e5f60718",
      childName: "Nisa",
      childAge: 6,
      childGender: "kız",
      tema: "Orman",
      mekan: "Kamp",
      gorev: "Hazine Bul",
      ders: "Sevgi",
      ton: "Komik",
      inlineImages: true,
      ...data,
    },
  });
  const find = (pattern) => [...db.store.entries()].filter(([k]) => pattern.test(k)).map(([, v]) => v);
  return {
    index,
    db,
    logs,
    falCalls,
    appleCalls,
    claudeRequests,
    claudeCalls: () => claudeCalls,
    request,
    account: () => find(/^accounts\/[^/]+$/)[0],
    deviceCount: () => find(/^usage\/[^/]+\/devices\//)[0]?.count ?? 0,
    globalCount: () => find(/^usage\/[^/]+$/)[0]?.freeCount ?? 0,
    storyRequest: () => find(/^storyRequests\//)[0],
  };
}

const falOk = (url) => ({ ok: true, status: 200, json: async () => ({ images: [{ url: typeof url === "string" ? url : IMAGE }], has_nsfw_concepts: [false] }), text: async () => "" });
const falFail = (status, body = SCENE_SECRET) => ({ ok: false, status, json: async () => ({}), text: async () => body });
const REQUEST_ID = "0123456789abcdef0123456789abcdef";

test("resimler KAPALIYKEN istemci ne gönderirse göndersin fal.ai çağrılmaz (masraf açığı kapalı)", async () => {
  for (const data of [{}, { inlineImages: true }, { skipImages: false }, { skipImages: false, inlineImages: true }]) {
    const s = load();
    const result = await s.index.generateStory(s.request(data));
    assert.equal(s.falCalls.length, 0, JSON.stringify(data));
    assert.equal(result.images, null);
    assert.equal(result.pages.length, 4);
    assert.ok(result.pages.every((p) => p.imageData === null && p.imageUrl === null));
    assert.equal(s.account().welcomeLeft, 2);
  }
});

test("resimler açık: eski uygulama (veri alamayan ya da istek numarası göndermeyen) resimsiz masal alır", async () => {
  for (const data of [{ inlineImages: undefined, skipImages: true, requestId: REQUEST_ID }, { requestId: undefined }]) {
    const s = load({ imagesEnabled: true });
    const result = await s.index.generateStory(s.request(data));
    assert.equal(result.images, null, JSON.stringify(data));
    assert.equal(s.falCalls.length, 0);
  }
});

/** Resimli masal yazdırır; [draw] aynı telefonun sayfa resmi isteğidir. */
async function illustrated(options = {}) {
  const s = load({ imagesEnabled: true, ...options });
  const story = await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  const draw = (page, extra = {}) =>
    s.index.drawStoryPage(
      s.request({ page, ticket: story.images.ticket, ...(page > 1 ? { reference: IMAGE } : {}), ...extra })
    );
  return { ...s, story, draw };
}

test("metin HEMEN gelir: masal yazdırılırken fal.ai çağrılmaz; resim için mühürlü bilet verilir", async () => {
  const s = await illustrated();
  assert.equal(s.falCalls.length, 0);
  assert.equal(s.story.pages.length, 4);
  assert.ok(s.story.pages.every((p) => p.text.includes(STORY_SECRET) && p.imageData === null));
  assert.equal(typeof s.story.images.ticket, "string");
  assert.equal(s.story.credits.total, 2);
  assert.equal(s.storyRequest().status, "delivered");
  assert.ok(!JSON.stringify([...s.db.store]).includes(SCENE_SECRET), "sahne tarifleri sunucuda SAKLANMAZ");
});

test("dört sayfa sırayla çizilir; 1. resim diğerlerine referanstır; hak harcanmış kalır", async () => {
  const s = await illustrated();
  for (const page of [1, 2, 3, 4]) {
    const result = await s.draw(page);
    assert.deepEqual([result.page, result.imageData, result.reason, result.creditRefunded], [page, IMAGE, null, false]);
  }
  assert.equal(s.falCalls.length, 4);
  assert.match(s.falCalls[2].body.prompt, new RegExp(SCENE_SECRET + " 3"), "sayfanın kendi sahnesi");
  assert.deepEqual(s.falCalls[2].body.image_urls, [IMAGE]);
  assert.equal(s.account().welcomeLeft, 2);
});

test("bir resim çizilemezse masal hakkı O ANDA ve yalnızca BİR kez geri verilir; sayaç denemeyi sayar", async () => {
  let broken = false;
  const s = await illustrated({ fal: () => (broken ? falFail(402) : falOk()) });
  await s.draw(1);
  broken = true;
  const second = await s.draw(2);
  assert.deepEqual([second.imageData, second.reason, second.creditRefunded, second.credits.total], [null, "unavailable", true, 3]);
  const third = await s.draw(3);
  assert.equal(third.creditRefunded, true);
  assert.equal(s.account().welcomeLeft, 3, "ikinci iade yok");
  assert.equal(s.deviceCount(), 1);
  assert.equal(s.storyRequest().status, "refunded");
  broken = false;
  assert.equal((await s.draw(4)).imageData, IMAGE, "iadeden sonra kalan sayfalar yine çizilir");
});

test("kesin başarısız sayfa yeniden istenirse fal.ai ÇAĞRILMAZ; aynı sebep döner", async () => {
  const s = await illustrated({ fal: () => falFail(422, "content_policy_violation") });
  await s.draw(1);
  const calls = s.falCalls.length;
  const again = await s.draw(1);
  assert.deepEqual([again.reason, again.creditRefunded], ["filtered", true]);
  assert.equal(s.falCalls.length, calls);
});

test("başarılı sayfa cevabı kaybolursa tekrar istenebilir ama en fazla 3 kez (masraf sınırı); fazlasında iade YOK", async () => {
  const s = await illustrated();
  for (let i = 0; i < 3; i++) assert.equal((await s.draw(1)).imageData, IMAGE);
  const fourth = await s.draw(1);
  assert.deepEqual([fourth.imageData, fourth.reason, fourth.creditRefunded], [null, "unavailable", false]);
  assert.equal(s.falCalls.length, 3);
  assert.equal(s.account().welcomeLeft, 2);
});

test("aynı sayfa çizilirken ikinci istek 'in-progress' alır (iki kez ücret ödenmez)", async () => {
  let release;
  const gate = new Promise((resolve) => (release = resolve));
  const s = await illustrated({ fal: () => gate.then(falOk) });
  const first = s.draw(1);
  await new Promise((resolve) => setImmediate(resolve));
  await assert.rejects(s.draw(1), (e) => e.code === "aborted" && e.details.reason === "in-progress");
  release();
  assert.equal((await first).imageData, IMAGE);
  assert.equal(s.falCalls.length, 1);
});

test("telefon resim tarifi YAZAMAZ: değiştirilmiş, uydurulmuş ya da süresi dolmuş bilet reddedilir", async () => {
  const s = await illustrated();
  const [body, mac] = s.story.images.ticket.split(".");
  const payload = JSON.parse(Buffer.from(body, "base64url").toString("utf8"));
  const forged = Buffer.from(JSON.stringify({ ...payload, s: ["evil", "evil", "evil", "evil"] })).toString("base64url");
  for (const ticket of [forged + "." + mac, body + ".AAAA", body, "", 42, "a.b.c"]) {
    await assert.rejects(s.draw(1, { ticket }), (e) => e.code === "invalid-argument", String(ticket).slice(0, 20));
  }
  const { sealTicket } = require("../tickets");
  const old = sealTicket({ ...payload, e: Date.now() - 1 }, "test-gizli-anahtar-0123456789");
  await assert.rejects(s.draw(1, { ticket: old }), (e) => e.details?.reason === "expired");
  const wrongKey = sealTicket(payload, "baska-anahtar");
  await assert.rejects(s.draw(1, { ticket: wrongKey }), (e) => e.code === "invalid-argument");
  assert.equal(s.falCalls.length, 0);
});

test("başka bir telefon bu bileti kullanamaz", async () => {
  const s = await illustrated();
  await assert.rejects(s.draw(1, { deviceId: "ffeeddccbbaa0099" }), (e) => e.code === "permission-denied");
  assert.equal(s.falCalls.length, 0);
});

test("2-4. sayfalar yalnızca sunucunun gönderdiği 1. resimle çizilir", async () => {
  const s = await illustrated();
  const other = "data:image/jpeg;base64,/9j/4BBBBBBBBBB=";
  await assert.rejects(s.draw(2), (e) => e.details?.reason === "reference-mismatch", "1. resim henüz yok");
  await s.draw(1);
  await assert.rejects(s.draw(2, { reference: other }), (e) => e.details?.reason === "reference-mismatch");
  await assert.rejects(s.draw(2, { reference: "https://example.com/x.jpg" }), (e) => e.code === "invalid-argument");
  await assert.rejects(s.draw(2, { reference: undefined }), (e) => e.code === "invalid-argument");
  assert.equal(s.falCalls.length, 1);
});

test("karakter kartı: 0. istekte çizilir; 1-4. sayfalar YALNIZCA ona bakılarak çizilir", async () => {
  const card = "data:image/jpeg;base64,/9j/4CARDCARDCA=";
  let calls = 0;
  const s = await illustrated({ fal: () => (++calls === 1 ? falOk(card) : falOk()) });
  assert.equal(s.story.images.card, true);
  assert.equal((await s.draw(0)).imageData, card);
  assert.match(s.falCalls[0].body.prompt, /Character reference sheet/);
  assert.match(s.falCalls[0].body.prompt, new RegExp(COMPANION));
  assert.equal(s.falCalls[0].body.image_urls, undefined);
  await assert.rejects(s.draw(1, { reference: IMAGE }), (e) => e.details?.reason === "reference-mismatch");
  for (const page of [1, 2, 3, 4]) assert.equal((await s.draw(page, { reference: card })).imageData, IMAGE);
  assert.deepEqual(s.falCalls.slice(1).map((c) => c.body.image_urls), [[card], [card], [card], [card]]);
  assert.match(s.falCalls[1].body.prompt, /companion is not in this scene/, "1. sayfada dost yok");
  assert.match(s.falCalls[2].body.prompt, new RegExp(COMPANION), "2. sayfada dost var");
  // 1. sayfanın resmi kartın yerine geçmez.
  await assert.rejects(s.draw(2, { reference: IMAGE }), (e) => e.details?.reason === "reference-mismatch");
  assert.equal(s.account().welcomeLeft, 2);
});

test("karakter kartı çizilemezse hak geri verilir", async () => {
  const s = await illustrated({ fal: () => falFail(402) });
  const result = await s.draw(0);
  assert.deepEqual([result.imageData, result.reason, result.creditRefunded], [null, "unavailable", true]);
  assert.equal(s.account().welcomeLeft, 3);
});

test("yalnızca kartı gelmiş masal yeniden teslim edilirse eksik sayfa yine iade edilir", async () => {
  let broken = false;
  const s = await illustrated({ fal: () => (broken ? falFail(402) : falOk()) });
  await s.draw(0);
  await new Promise((resolve) => setTimeout(resolve, 5));
  const again = await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  broken = true;
  const result = await s.index.drawStoryPage(s.request({ page: 0, ticket: again.images.ticket }));
  assert.equal(result.creditRefunded, true);
});

test("geçersiz sayfa numarası ve resimler kapalıyken istek reddedilir", async () => {
  const s = await illustrated();
  for (const page of [-1, 5, "1", 1.5]) {
    await assert.rejects(s.draw(page, { reference: IMAGE }), (e) => e.code === "invalid-argument", String(page));
  }
  const off = load();
  await assert.rejects(off.index.drawStoryPage(off.request({ page: 1, ticket: s.story.images.ticket })), (e) => e.details?.reason === "images-disabled");
  assert.equal(off.falCalls.length, 0);
});

test("masal yeniden teslim edilince eski bilet geçersiz olur", async () => {
  const s = await illustrated();
  await new Promise((resolve) => setTimeout(resolve, 5));
  await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  await assert.rejects(s.draw(1), (e) => e.details?.reason === "expired");
});

test("resim istendiyse masal ulaşmıştır: aynı istek numarası yeni masal için yeni hak düşer", async () => {
  for (const page of [0, 1]) {
    const s = await illustrated();
    await s.draw(page);
    await new Promise((resolve) => setTimeout(resolve, 5));
    await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
    assert.equal(s.account().welcomeLeft, 1, `sayfa ${page}`);
    assert.equal(s.storyRequest().redeliveries, 0, `sayfa ${page}`);
  }
});

test("gönderilmiş bir resmin yeniden çizimi başarısız olursa hak GERİ VERİLMEZ (resimleri alıp hakkı geri kazanma yok)", async () => {
  let broken = false;
  const s = await illustrated({ fal: () => (broken ? falFail(402) : falOk()) });
  for (const page of [0, 1, 2, 3, 4]) await s.draw(page, page ? { reference: IMAGE } : {});
  broken = true;
  for (const page of [4, 0, 2]) {
    const result = await s.draw(page, page ? { reference: IMAGE } : {});
    assert.deepEqual([result.reason, result.creditRefunded], ["unavailable", false], `sayfa ${page}`);
  }
  assert.equal(s.account().welcomeLeft, 2);
});

test("referans resim bozuk yazılsa da modele baytlardan yeniden kurulan resim gider", async () => {
  const s = await illustrated();
  await s.draw(0);
  for (const [page, reference] of [[1, IMAGE.replace("==", "")], [2, IMAGE.replace("jpeg", "png")]]) {
    await s.draw(page, { reference });
    assert.deepEqual(s.falCalls.at(-1).body.image_urls, [IMAGE], reference);
  }
  const fake = "data:image/jpeg;base64," + Buffer.from("resim değil").toString("base64");
  await assert.rejects(s.draw(3, { reference: fake }), (e) => e.code === "invalid-argument");
  assert.equal(s.account().welcomeLeft, 2);
});

test("hiç resim isteyemeden kaybolan masalın yeniden tesliminde eksik resim iade EDİLİR", async () => {
  const s = await illustrated({ fal: () => falFail(402) });
  await new Promise((resolve) => setTimeout(resolve, 5));
  const again = await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  const result = await s.index.drawStoryPage(s.request({ page: 1, ticket: again.images.ticket }));
  assert.equal(result.creditRefunded, true);
  assert.equal(s.account().welcomeLeft, 3);
});

test("Claude reddederse (ücret oluştu): hak geri verilir ama günlük sayaç denemeyi sayar", async () => {
  const s = load({ claude: () => ({ stop_reason: "refusal", content: [] }) });
  await assert.rejects(s.index.generateStory(s.request()), (e) => e.code === "failed-precondition");
  assert.equal(s.account().welcomeLeft, 3);
  assert.equal(s.deviceCount(), 1);
});

test("Claude hata koduyla dönerse (ücret yok): hak VE sayaç geri verilir", async () => {
  const s = load({ claude: () => { throw new FakeApiError(529); } });
  await assert.rejects(s.index.generateStory(s.request()), (e) => e.code === "unavailable");
  assert.equal(s.account().welcomeLeft, 3);
  assert.equal(s.deviceCount(), 0);
});

test("Claude bağlantısı koparsa (ücret oluşmuş olabilir): sayaç denemeyi sayar", async () => {
  const s = load({ claude: () => { throw new FakeApiError(undefined); } });
  await assert.rejects(s.index.generateStory(s.request()), (e) => e.code === "unavailable");
  assert.equal(s.account().welcomeLeft, 3);
  assert.equal(s.deviceCount(), 1);
});

test("telefona ulaşmayan masal aynı istek numarasıyla gelince İKİNCİ hak düşmez", async () => {
  const s = load();
  await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  const again = await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  assert.equal(again.pages.length, 4);
  assert.equal(s.account().welcomeLeft, 2);
  assert.equal(s.deviceCount(), 2, "yapay zekâ yeniden çalıştı: sayaç artar");
});

test("teslim edilmiş masalın numarasıyla bilerek hata çıkarmak hakkı geri KAZANDIRMAZ", async () => {
  let refuse = false;
  const s = load({ claude: () => (refuse ? { stop_reason: "refusal", content: [] } : claudeStory()) });
  await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  refuse = true;
  for (let i = 0; i < 3; i++) await assert.rejects(s.index.generateStory(s.request({ requestId: REQUEST_ID })));
  assert.equal(s.account().welcomeLeft, 2);
});

test("bozuk istek numarası reddedilir; hak düşmez", async () => {
  const s = load();
  await assert.rejects(s.index.generateStory(s.request({ requestId: "../accounts" })), (e) => e.code === "invalid-argument");
  assert.equal(s.account(), undefined);
});

test("teslim kaydı yazılamasa bile masal gönderilir", async () => {
  const s = load();
  const run = s.db.runTransaction.bind(s.db);
  let transactions = 0;
  s.db.runTransaction = async (fn) => {
    if (++transactions === 2) throw new Error("veritabanı yok");
    return run(fn);
  };
  const result = await s.index.generateStory(s.request({ requestId: REQUEST_ID }));
  assert.equal(result.pages.length, 4);
  assert.equal(s.account().welcomeLeft, 2);
});

test("günlüklere masal metni, sahne tarifi ve bilet yazılmaz (fal.ai hata gövdesi tarifi geri yansıtsa da)", async () => {
  for (const status of [402, 422, 500]) {
    const s = await illustrated({ fal: () => falFail(status, `bad prompt: ${SCENE_SECRET}`) });
    await s.draw(1);
    const all = s.logs.join("\n");
    assert.ok(!all.includes(SCENE_SECRET), `HTTP ${status}: sahne tarifi günlükte`);
    assert.ok(!all.includes(STORY_SECRET), `HTTP ${status}: masal metni günlükte`);
    assert.ok(!all.includes(s.story.images.ticket.slice(0, 40)), `HTTP ${status}: bilet günlükte`);
  }
});

test("bildirim resimleri ayrı belgelere silinme tarihiyle yazılır; bozuk olanlar atlanır", async () => {
  const s = load();
  await s.index.reportStory({
    auth: { uid: "u" },
    data: {
      pages: ["bir", "iki"],
      images: [
        { page: 1, data: IMAGE },
        { page: 2, data: "https://example.com/x.jpg" },
        { page: 9, data: IMAGE },
        { page: 3, data: "data:image/jpeg;base64," + "A".repeat(950_001) },
      ],
    },
  });
  const report = [...s.db.store.entries()].find(([k]) => k.startsWith("reports/") && !k.includes("/images/"));
  assert.deepEqual(report[1].imagePages, [1]);
  const images = [...s.db.store.entries()].filter(([k]) => k.includes("/images/"));
  assert.equal(images.length, 1);
  assert.equal(images[0][0], `${report[0].replace(/^reports\//, "reports/")}/images/1`);
  assert.equal(images[0][1].data, IMAGE);
  assert.ok(images[0][1].expireAt.ms > Date.now());
});

test("bildirim seli: yeni oturumlar açılsa da resim saklama ve toplam bildirim günlük tavanla sınırlı", async () => {
  const s = load();
  const report = (uid) => s.index.reportStory({ auth: { uid }, data: { pages: ["bir"], images: [{ page: 1, data: IMAGE }] } });
  const count = (pattern) => [...s.db.store.keys()].filter((k) => pattern.test(k)).length;
  for (let i = 0; i < 500; i++) await report(`u${i}`);
  assert.equal(count(/\/images\//), 50, "50 bildirimden sonrası resimsiz kabul edilir");
  assert.equal(count(/^reports\/[^/]+$/), 500);
  await assert.rejects(report("yeni"), (e) => e.code === "resource-exhausted");
  assert.equal(count(/^reports\/[^/]+$/), 500);
});

test("daha önce kullanılmış (yeniden gönderilen) App Check jetonu reddedilir: hak düşmez, Claude çağrılmaz", async () => {
  const s = load();
  const replay = (req) => ({ ...req, app: { appId: "1:123:android:abc", alreadyConsumed: true } });
  await assert.rejects(
    () => s.index.generateStory(replay(s.request())),
    (e) => e.code === "unauthenticated" && e.details?.reason === "replayed-token"
  );
  assert.equal(s.claudeCalls(), 0);
  assert.equal(s.account(), undefined, "hesap açılmamalı, hediye düşmemeli");

  for (const name of ["drawStoryPage", "redeemPurchase"]) {
    await assert.rejects(
      () => s.index[name](replay(s.request({ page: 1, productId: "masal_1", purchaseToken: "a".repeat(40) }))),
      (e) => e.code === "unauthenticated" && e.details?.reason === "replayed-token",
      name
    );
  }
  await assert.rejects(
    () =>
      s.index.redeemAppStorePurchase({
        ...s.request({ platform: "ios", deviceId: "ab".repeat(16), productId: "masal_1", transactionId: "2000000123" }),
        app: { appId: "1:123:ios:abc", alreadyConsumed: true },
      }),
    (e) => e.code === "unauthenticated" && e.details?.reason === "replayed-token",
    "redeemAppStorePurchase"
  );

  // İlk kez kullanılan jeton geçer.
  const ok = await s.index.generateStory({ ...s.request(), app: { appId: "1:123:android:abc", alreadyConsumed: false } });
  assert.equal(ok.pages.length, 4);
});

test("jetonu tüketen (consumeAppCheckToken) HER fonksiyon kullanılmış jetonu reddeder", () => {
  const source = require("node:fs").readFileSync(require.resolve("../index.js"), "utf8");
  const blocks = source.split(/(?=^exports\.)/m).filter((b) => b.startsWith("exports."));
  const consuming = blocks.filter((b) => /consumeAppCheckToken:\s*ENFORCE_APP_CHECK/.test(b));
  assert.ok(consuming.length >= 3, "generateStory, drawStoryPage, redeemPurchase");
  for (const block of consuming) {
    const name = block.match(/^exports\.(\w+)/)[1];
    assert.match(block, /rejectReplayedAppCheckToken\(request\)/, `${name} kullanılmış jetonu reddetmeli`);
  }
});

// ─── Kahramanın görünümü: sunucu seçer, Claude yazar, sunucu doğrular ───

const sentLook = (s) => {
  const prompt = s.claudeRequests[0].messages[0].content;
  const field = (label) => prompt.match(new RegExp(`- ${label}: (.+)`))[1];
  return { prompt, skin: field("Ten"), hair: field("Saç"), eyes: field("Göz"), feature: field("Ayırt edici ayrıntı") };
};

const describing = (text) => () => {
  const story = JSON.parse(claudeStory().content[0].text);
  story.character_description = text;
  return { stop_reason: "end_turn", content: [{ type: "text", text: JSON.stringify(story) }] };
};

test("görünüm: istekte seçilen görünüm Claude'a verilir; Claude seçilene uyarsa tarifi aynen resim modeline gider", async () => {
  // Sahte Claude, istekteki satırları İngilizce tarife aynen yazar (gerçek Claude'dan beklenen davranış).
  const echo = (body) => {
    const prompt = body.messages[0].content;
    const field = (label) => prompt.match(new RegExp(`- ${label}: (.+)`))[1];
    const feature = field("Ayırt edici ayrıntı");
    return describing(
      `a 6-year-old girl with ${field("Ten")}, ${field("Saç")}, ${field("Göz")}${feature.startsWith("yok") ? "" : `, ${feature}`}, wearing a green coat`
    )();
  };
  const s = await illustrated({ claude: echo });
  const look = sentLook(s);
  assert.ok(look.prompt.indexOf("Kahramanın görünümü") > look.prompt.indexOf("</secimler>"), "seçimler bloğunun dışında");
  assert.match(look.hair, /hair|bob/);
  await s.draw(0);
  const card = s.falCalls[0].body.prompt;
  assert.match(card, /wearing a green coat/, "Claude'un kıyafeti korunur");
  for (const part of [look.skin, look.hair, look.eyes]) assert.ok(card.includes(part), part);
  assert.ok(s.logs.some((l) => l.includes('"lookFallback":false')));
});

test("görünüm: Claude yetersiz tarif yazarsa masal başarısız olmaz; resim modeline sunucunun seçtiği görünüm gider", async () => {
  const overflow = "Pıtır sürekli ninni gibi mırıldanır. Nakarat: 'Uyu köyüm, uyu' sayfa 1, 3, 4.";
  for (const bad of ["a small girl", overflow, ""]) {
    const s = await illustrated({ claude: describing(bad) });
    const look = sentLook(s);
    await s.draw(0);
    const card = s.falCalls[0].body.prompt;
    assert.match(card, /a 6-year-old girl with /, bad);
    for (const part of [look.skin, look.hair, look.eyes]) assert.ok(card.includes(part), `${bad}: ${part}`);
    assert.ok(!card.includes("Pıtır") && !card.includes("small girl"), "yetersiz tarif resim modeline gitmez");
    assert.ok(s.logs.some((l) => l.includes('"lookFallback":true')), bad);
    assert.equal(s.account().welcomeLeft, 2, "masal yine teslim edilir ve hak harcanır");
  }
});

test("görünüm: seçim her masal için yeniden yapılır (kahramanın adı ya da cinsiyeti görünümü sabitlemez)", async () => {
  const seen = new Set();
  for (let i = 0; i < 6; i++) {
    const s = load();
    await s.index.generateStory(s.request({ childName: "Alperen", childGender: "erkek", inlineImages: false }));
    const look = sentLook(s);
    seen.add([look.skin, look.hair, look.eyes, look.feature].join("|"));
  }
  assert.ok(seen.size >= 5, `aynı çocuk için 6 masalda ${seen.size} farklı görünüm`);
});

// ─── Dost karakterin adı: sunucu seçer, Claude kullanır ───

const sentFriend = (s) => s.claudeRequests[0].messages[0].content.match(/Dostun adı \(sunucu seçti\): ([^.]+)\./)?.[1];

test("dost adı: sunucu seçer ve isteğe yazar; Claude kullanırsa günlüğe friendNamed:true, kullanmazsa false", async () => {
  const using = (body) => {
    const name = body.messages[0].content.match(/Dostun adı \(sunucu seçti\): ([^.]+)\./)[1];
    const story = JSON.parse(claudeStory().content[0].text);
    story.pages[1].text = `Kahraman ${name}'la tanıştı. Güzel bir gün başladı.`;
    return { stop_reason: "end_turn", content: [{ type: "text", text: JSON.stringify(story) }] };
  };
  const s = load();
  await s.index.generateStory(s.request({ inlineImages: false }));
  assert.ok(!s.logs.some((l) => l.includes('"friendNamed":true')), "varsayılan sahte masalda ad yok");
  assert.ok(s.logs.some((l) => l.includes('"friendNamed":false')));

  const t = load({ claude: using });
  await t.index.generateStory(t.request({ inlineImages: false }));
  const name = sentFriend(t);
  assert.ok(name && name.length >= 3, "istekte dost adı yok");
  assert.ok(t.logs.some((l) => l.includes('"friendNamed":true')));
  assert.ok(!t.logs.some((l) => l.includes(name)), "ad günlüğe yazılmaz");
});

test("dost adı: dost türüne uygun listeden gelir ve çocuğun adıyla aynı olmaz", async () => {
  const { POOLS } = require("../companion");
  const cases = [["Robot", POOLS.ROBOT], ["Uzaylı", POOLS.UZAY], ["Büyücü", POOLS.SIHIR], ["Tilki", POOLS.GENERAL]];
  for (const [dostKarakter, pool] of cases) {
    const s = load();
    await s.index.generateStory(s.request({ dostKarakter, inlineImages: false }));
    assert.ok(pool.includes(sentFriend(s)), `${dostKarakter}: ${sentFriend(s)}`);
  }
  const same = load();
  await same.index.generateStory(same.request({ childName: POOLS.GENERAL[0], inlineImages: false }));
  assert.notEqual(sentFriend(same), POOLS.GENERAL[0]);
});

test("dost adı: aynı çocuk ve aynı dost türüyle art arda masallarda adlar çeşitlenir", async () => {
  const seen = new Set();
  for (let i = 0; i < 6; i++) {
    const s = load();
    await s.index.generateStory(s.request({ childName: "Alperen", dostKarakter: "Tavşan", inlineImages: false }));
    seen.add(sentFriend(s));
  }
  assert.ok(seen.size >= 5, `6 masalda ${seen.size} farklı ad`);
});

// ─── iPhone: cihaz hesabı ve App Store satın alması ───

const IOS_DEVICE = "0123456789abcdef0123456789abcdef";
const IOS_APP = { appId: "1:123:ios:abc", alreadyConsumed: false };
const appleJws = (payload) =>
  `${Buffer.from("{}").toString("base64url")}.${Buffer.from(JSON.stringify(payload)).toString("base64url")}.imza`;
const appleOk = (payload) => ({ ok: true, status: 200, text: async () => JSON.stringify({ signedTransactionInfo: appleJws(payload) }) });
const appleStatus = (status) => ({ ok: false, status, text: async () => "" });

/** iPhone'dan gelen istek (App Check jetonu iOS uygulamasından). */
const iosRequest = (s, data = {}) => ({ ...s.request({ platform: "ios", deviceId: IOS_DEVICE, ...data }), app: IOS_APP });

async function iosToken(s) {
  const r = await s.index.getCredits(iosRequest(s));
  return r.accountTag;
}

const appleTx = (token, extra = {}) => ({
  transactionId: "2000000123",
  bundleId: "com.albatixsoft.benimmasalim",
  productId: "masal_5",
  type: "Consumable",
  quantity: 1,
  appAccountToken: token,
  purchaseDate: 1766300000000,
  environment: "Production",
  ...extra,
});

test("iPhone: hesap açılır (3 hediye); hesap bağı UUID; aynı kimlik Android'deki hesapla karışmaz", async () => {
  const s = load();
  const r = await s.index.getCredits(iosRequest(s));
  assert.equal(r.credits.total, 3);
  assert.match(r.accountTag, /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/);
  const android = await s.index.getCredits({ ...s.request(), auth: { uid: "uid-2" } });
  assert.match(android.accountTag, /^[0-9a-f]{40}$/);
  assert.equal([...s.db.store.keys()].filter((k) => /^accounts\/[^/]+$/.test(k)).length, 2);
});

test("iPhone: platform ile App Check uygulaması uyuşmazsa ya da kimlik biçimi yanlışsa hesap açılmaz", async () => {
  const s = load();
  await assert.rejects(
    () => s.index.getCredits({ ...s.request({ platform: "ios", deviceId: IOS_DEVICE }), app: { appId: "1:123:android:abc" } }),
    (e) => e.code === "invalid-argument"
  );
  await assert.rejects(
    () => s.index.getCredits({ ...s.request(), app: IOS_APP }),
    (e) => e.code === "invalid-argument",
    "Android kimliğiyle iOS uygulamasından"
  );
  await assert.rejects(() => s.index.getCredits(iosRequest(s, { deviceId: "a1b2c3d4e5f60718" })), (e) => e.code === "invalid-argument");
  assert.equal(s.account(), undefined);
});

test("App Store satın alması: Apple'a sorulur, hak bir kez eklenir; tekrar gelirse eklenmez; uygulama işlemi bitirir", async () => {
  let token;
  const s = load({ apple: () => appleOk(appleTx(token)) });
  token = await iosToken(s);
  const first = await s.index.redeemAppStorePurchase(iosRequest(s, { productId: "masal_5", transactionId: "2000000123" }));
  assert.equal(first.status, "credited");
  assert.equal(first.consumed, false, "App Store'da işlemi uygulama bitirir");
  assert.equal(first.credits.paidCredits, 5);
  assert.equal(s.appleCalls.length, 1);
  assert.equal(s.appleCalls[0].url, "https://api.storekit.itunes.apple.com/inApps/v1/transactions/2000000123");

  const again = await s.index.redeemAppStorePurchase(iosRequest(s, { productId: "masal_5", transactionId: "2000000123" }));
  assert.equal(again.status, "already");
  assert.equal(s.account().paidCredits, 5);
  const purchase = [...s.db.store.entries()].find(([k]) => k.startsWith("purchases/"))[1];
  assert.equal(purchase.store, "apple");
  assert.equal(purchase.orderId, "2000000123");
  assert.equal(purchase.test, false);
  assert.ok(!s.logs.join("\n").includes("2000000123"), "işlem numarası günlüğe yazılmaz");
});

test("App Store satın alması: başka cihazın, ucuz paketin, iade edilmişin işlemi hak vermez", async () => {
  let token;
  let response;
  const s = load({ apple: () => appleOk(response()) });
  token = await iosToken(s);
  const redeem = (productId = "masal_5") => s.index.redeemAppStorePurchase(iosRequest(s, { productId, transactionId: "2000000123" }));

  response = () => appleTx("ffffffff-0000-0000-0000-000000000000");
  await assert.rejects(redeem, (e) => e.code === "permission-denied" && e.details?.reason === "wrong-account");
  // masal_1 alınıp masal_30 istenemez.
  response = () => appleTx(token, { productId: "masal_1" });
  await assert.rejects(() => redeem("masal_30"), (e) => e.code === "failed-precondition");
  response = () => appleTx(token, { revocationDate: 1766300100000 });
  await assert.rejects(redeem, (e) => e.code === "failed-precondition" && e.details?.reason === "canceled");
  response = () => appleTx(token, { bundleId: "com.baska.uygulama" });
  await assert.rejects(redeem, (e) => e.code === "failed-precondition");
  assert.equal(s.account().paidCredits, 0);
});

test("App Store satın alması: Apple'a ulaşılamazsa hak eklenmez, 'unavailable' (uygulama işlemi bitirmez, sonra dener)", async () => {
  const s = load({ apple: () => appleStatus(503) });
  await iosToken(s);
  await assert.rejects(
    () => s.index.redeemAppStorePurchase(iosRequest(s, { productId: "masal_5", transactionId: "2000000123" })),
    (e) => e.code === "unavailable"
  );
  assert.equal(s.account().paidCredits, 0);
});

test("App Store satın alması: sandbox (App Review, TestFlight) işlemi test olarak kaydedilir", async () => {
  let token;
  const s = load({ apple: (url) => (url.includes("sandbox") ? appleOk(appleTx(token, { environment: "Sandbox" })) : appleStatus(404)) });
  token = await iosToken(s);
  const r = await s.index.redeemAppStorePurchase(iosRequest(s, { productId: "masal_5", transactionId: "2000000123" }));
  assert.equal(r.status, "credited");
  const purchase = [...s.db.store.entries()].find(([k]) => k.startsWith("purchases/"))[1];
  assert.equal(purchase.test, true);
});

test("App Store satın alması: Android'den, bozuk numarayla ya da bilinmeyen ürünle istenemez; Apple'a gidilmez", async () => {
  const s = load({ apple: () => appleStatus(500) });
  await assert.rejects(
    () => s.index.redeemAppStorePurchase(s.request({ productId: "masal_5", transactionId: "2000000123" })),
    (e) => e.code === "invalid-argument"
  );
  await assert.rejects(
    () => s.index.redeemAppStorePurchase(iosRequest(s, { productId: "masal_5", transactionId: "12a" })),
    (e) => e.code === "invalid-argument"
  );
  await assert.rejects(
    () => s.index.redeemAppStorePurchase(iosRequest(s, { productId: "bedava_100", transactionId: "2000000123" })),
    (e) => e.code === "invalid-argument"
  );
  assert.equal(s.appleCalls.length, 0);
});

test("App Store iadesi: bildirim gelince Apple'a sorulur, kullanılmamış hak geri alınır; sahte bildirim bir şey yapmaz", async () => {
  let token;
  let revoked = false;
  const s = load({ apple: () => appleOk(appleTx(token, revoked ? { revocationDate: 1766300200000 } : {})) });
  token = await iosToken(s);
  await s.index.redeemAppStorePurchase(iosRequest(s, { productId: "masal_5", transactionId: "2000000123" }));
  assert.equal(s.account().paidCredits, 5);

  const notify = async (tx) => {
    let status;
    const res = { status: (c) => ((status = c), res), send: () => res };
    const signedPayload = appleJws({
      notificationType: "REFUND",
      data: { bundleId: "com.albatixsoft.benimmasalim", signedTransactionInfo: appleJws(tx) },
    });
    await s.index.appStoreNotifications({ method: "POST", body: { signedPayload } }, res);
    return status;
  };

  // Sahte bildirim: Apple iade demiyorsa hak geri alınmaz.
  assert.equal(await notify(appleTx(token)), 200);
  assert.equal(s.account().paidCredits, 5);
  // Bizde kaydı olmayan işlem için Apple'a hiç sorulmaz.
  const before = s.appleCalls.length;
  assert.equal(await notify(appleTx(token, { transactionId: "999" })), 200);
  assert.equal(s.appleCalls.length, before);

  revoked = true;
  assert.equal(await notify(appleTx(token)), 200);
  assert.equal(s.account().paidCredits, 0);
  // Aynı iade ikinci kez uygulanmaz.
  assert.equal(await notify(appleTx(token)), 200);
  const voids = [...s.db.store.entries()].filter(([k, v]) => k.includes("/ledger/") && v.type === "void");
  assert.equal(voids.length, 1);
});

// ─── İADE KORUMASI: satın alınmış hak harcanmadan hemen önce iade listesine bakılır ───

const PURCHASE_TOKEN = "token-iade-denemesi-1234567890";
const DAY = 24 * 60 * 60 * 1000;

/** Yalnızca satın alınmış hakkı olan (1 hak) ve yeni satın alma yapmış hesabı hazırlar. */
function seedPaidOnlyAccount(s) {
  const accountId = accountIdFor("a1b2c3d4e5f60718", "test-gizli-anahtar-0123456789");
  const nowMs = Date.now();
  s.db.store.set(`accounts/${accountId}`, {
    createdAtMs: nowMs - 5 * DAY,
    welcomeLeft: 0,
    paidCredits: 1,
    monthlyClaimedPeriod: 0,
    generatedCount: 3,
    refundedCount: 0,
    refundDebt: 0,
    lastPurchaseAtMs: nowMs - 60_000,
    lastSeenAtMs: nowMs,
  });
  s.db.store.set(`purchases/${purchaseDocId(PURCHASE_TOKEN)}`, {
    accountId,
    productId: "masal_1",
    orderId: "GPA.1",
    credits: 1,
    test: false,
    voided: false,
    consumed: true,
  });
  return accountId;
}

const fakePlay = (list) => {
  const calls = [];
  return { calls, listVoidedPurchases: async (since) => (calls.push(since), list()) };
};

test("iade koruması: satın alıp hemen iade eden, sunucu iadeyi zamanlayıcıdan öğrenmeden o hakla masal YAZDIRAMAZ", async () => {
  const play = fakePlay(async () => [{ purchaseToken: PURCHASE_TOKEN, voidedTimeMillis: String(Date.now()) }]);
  const s = load({ play });
  seedPaidOnlyAccount(s);
  await assert.rejects(s.index.generateStory(s.request()), (e) => e.code === "resource-exhausted" && e.details?.reason === "no-credits");
  assert.equal(play.calls.length, 1, "hak harcanmadan önce iade listesi okundu");
  assert.equal(s.claudeCalls(), 0, "iade edilmiş hak için Claude'a ücret ödenmedi");
  assert.equal(s.account().paidCredits, 0);
  assert.equal(s.account().refundedCount, 1);
});

test("iade koruması: iade yoksa satın alınmış hak normal harcanır (kullanıcı beklemez, masal yazılır)", async () => {
  const play = fakePlay(async () => []);
  const s = load({ play });
  seedPaidOnlyAccount(s);
  const result = await s.index.generateStory(s.request());
  assert.equal(result.pages.length, 4);
  assert.equal(play.calls.length, 1);
  assert.equal(s.account().paidCredits, 0);
  assert.equal(s.claudeCalls(), 1);
});

test("iade koruması: Google'a ulaşılamazsa masal ENGELLENMEZ; hata günlüğe yazılır", async () => {
  const play = fakePlay(async () => Promise.reject(Object.assign(new Error("Play API'ye ulaşılamadı"), { kind: "transient" })));
  const s = load({ play });
  seedPaidOnlyAccount(s);
  const result = await s.index.generateStory(s.request());
  assert.equal(result.pages.length, 4);
  assert.ok(s.logs.some((l) => l.includes("Harcama öncesi iade kontrolü yapılamadı")));
});

test("iade koruması: ücretsiz hakla yazılan masalda Google'a hiç sorulmaz (gecikme ve kota harcanmaz)", async () => {
  const play = fakePlay(async () => []);
  const s = load({ play });
  await s.index.generateStory(s.request());
  assert.equal(play.calls.length, 0);
  assert.equal(s.account().welcomeLeft, 2);
});
