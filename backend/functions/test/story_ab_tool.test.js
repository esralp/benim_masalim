// Masal promptu A/B deneme araçları (tools/): girdiler, ölçümler ve betik. Claude'a hiç çağrı yapmaz;
// gerçek çağrıdan sonraki hat sahte bir SDK ile sınanır. Canlı talimatın testleri story.test.js'te.
const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const live = require("../story");
const v1 = require("../tools/story_v1");
const { validateStoryInput } = require("../validation");
const { pickAppearance } = require("../appearance");
const { pickCompanionName } = require("../companion");
const { STORY_AB_INPUTS } = require("../tools/story_ab_inputs");
const { computeMetrics, longestRun } = require("../tools/story_metrics");
const ab = require("../tools/story-ab");

const root = path.join(__dirname, "..");

// ─── Arşivlenmiş eski sürüm ve girdiler ───

test("arşivlenmiş eski sürüm (v1) değişmeden duruyor: karşılaştırmanın dayanağı", () => {
  assert.ok(v1.SYSTEM_PROMPT.includes("Masal tam 4 sayfa"));
  assert.ok(!v1.SYSTEM_PROMPT.includes("plot_outline"));
  assert.deepEqual(v1.lengthGuide(1), { sentences: "6-8", words: "60-80" });
  assert.deepEqual(v1.lengthGuide(5), { sentences: "8-10", words: "100-130" });
  assert.deepEqual(v1.lengthGuide(9), { sentences: "10-12", words: "130-160" });
  assert.equal(v1.PAGE_COUNT, live.PAGE_COUNT);
});

test("deneme girdileri: sekiz tane, hepsi sunucu doğrulamasından geçer, kimlikler benzersiz, yaşlar ve tonlar çeşitli", () => {
  assert.equal(STORY_AB_INPUTS.length, 8);
  assert.equal(new Set(STORY_AB_INPUTS.map((i) => i.id)).size, 8);
  for (const { id, body } of STORY_AB_INPUTS) {
    const out = validateStoryInput(body);
    assert.equal(out.childName, body.childName, id);
    assert.equal(out.ton, body.ton, id);
  }
  const ages = STORY_AB_INPUTS.map((i) => i.body.childAge);
  assert.ok(ages.some((a) => a <= 3) && ages.some((a) => a >= 4 && a <= 6) && ages.some((a) => a >= 7));
  const tones = new Set(STORY_AB_INPUTS.map((i) => i.body.ton));
  for (const tone of ["Sakin", "Komik", "Korkunç", "Duygusal"]) assert.ok(tones.has(tone), `ton yok: ${tone}`);
  // Üç iskelet türü de denenir (sıra no % 3).
  assert.equal(new Set(STORY_AB_INPUTS.map((_, i) => live.ARC_IDS[i % live.ARC_IDS.length])).size, 3);
});

// ─── Betik ───

test("araç: seçenekler ve sürümler", () => {
  assert.deepEqual(ab.parseArgs([]).arms, ["v1", "v2", "v2long"]);
  const o = ab.parseArgs(["--arms", "v1,v2", "--inputs", "1,mert-5-korkunc", "--concurrency", "2", "--dry-run"]);
  assert.deepEqual(o.arms, ["v1", "v2"]);
  assert.equal(o.concurrency, 2);
  assert.equal(o.dryRun, true);
  assert.throws(() => ab.parseArgs(["--arms", "x"]), /Bilinmeyen sürüm/);
  assert.throws(() => ab.parseArgs(["--yok"]), /Bilinmeyen seçenek/);
  assert.throws(() => ab.parseArgs(["--out"]), /değer eksik/);
  assert.deepEqual(ab.selectInputs(["2", "mert-5-korkunc"]).map((i) => i.id), ["kerem-3-komik", "mert-5-korkunc"]);
  assert.throws(() => ab.selectInputs(["99"]), /Bilinmeyen istek/);
  assert.match(ab.productionModel(), /^claude-/);
});

test("araç: 'v1' arşivdeki eski talimatı ve plot_outline'sız şemayı, 'v2' ve 'v2long' canlı story.js'i kullanır", () => {
  const body = validateStoryInput(STORY_AB_INPUTS[0].body);
  const old = ab.ARMS.v1.build(body);
  assert.equal(old.system, v1.SYSTEM_PROMPT);
  assert.equal(old.user, v1.buildUserPrompt(body));
  assert.equal(old.schema.properties.plot_outline, undefined);
  assert.deepEqual(old.schema.required, ["character_description", "companion_description", "pages"]);
  const a = ab.ARMS.v2.build(body, "uc_deneme");
  const b = ab.ARMS.v2long.build(body, "uc_deneme");
  assert.equal(a.system, live.SYSTEM_PROMPT);
  assert.equal(a.system, b.system);
  assert.equal(a.user, live.buildUserPrompt(body, { arc: "uc_deneme", lengthProfile: "current" }));
  assert.notEqual(a.user, b.user);
  assert.deepEqual(a.schema, live.STORY_SCHEMA);
});

test("araç: v2 sürümleri canlıdaki gibi sunucu seçimli görünümü ve dost adını isteğe ekler; v1 eklemez", () => {
  const body = validateStoryInput(STORY_AB_INPUTS[0].body);
  const look = pickAppearance(body.childGender, () => 0.3);
  const companionName = pickCompanionName(body.dostKarakter, body.childName, () => 0.3);
  for (const arm of ["v2", "v2long"]) {
    const built = ab.ARMS[arm].build(body, "uc_deneme", { appearance: look, companionName });
    assert.ok(built.user.includes(`- Saç: ${look.hair}`), arm);
    assert.ok(built.user.includes(`Dostun adı (sunucu seçti): ${companionName}.`), arm);
    assert.equal(built.user, live.buildUserPrompt(body, { arc: "uc_deneme", lengthProfile: arm === "v2" ? "current" : "long", appearance: look, companionName }));
  }
  const old = ab.ARMS.v1.build(body, "uc_deneme", { appearance: look, companionName }).user;
  assert.ok(!old.includes("Kahramanın görünümü") && !old.includes("Dostun adı"));
});

test("araç: okuma sırası tohumludur (tekrarlanabilir) ve tüm sürümleri içerir", () => {
  const arms = ["v1", "v2", "v2long"];
  assert.deepEqual(ab.shuffled(arms, 3), ab.shuffled(arms, 3));
  for (let seed = 1; seed <= 8; seed++) assert.deepEqual([...ab.shuffled(arms, seed)].sort(), [...arms].sort());
  const orders = new Set(Array.from({ length: 8 }, (_, i) => ab.shuffled(arms, i + 1).join()));
  assert.ok(orders.size > 1, "sıra hep aynı: kör okuma anlamsız olur");
});

test("deneme aracının istek ayarları (kopya) index.js'teki canlı çağrıyla aynı kalır", () => {
  const src = fs.readFileSync(path.join(root, "index.js"), "utf8");
  const call = src.slice(src.indexOf("client.beta.messages.create("), src.indexOf("{ signal }"));
  for (const setting of ["max_tokens: 16000", 'betas: ["server-side-fallback-2026-07-01"]', 'fallbacks: "default"', 'effort: "medium"', 'type: "json_schema"']) {
    assert.ok(call.includes(setting), `index.js'te değişmiş, tools/story-ab.js'i güncelleyin: ${setting}`);
  }
  assert.ok(src.includes("timeout: CLAUDE_TIMEOUT_MS") && src.includes("CLAUDE_TIMEOUT_MS = 150_000"), "zaman aşımı değişmiş: tools/story-ab.js'teki 150_000'i güncelleyin");
});

test("araç: --dry-run API anahtarı olmadan çağrı yapmadan istemleri yazar", () => {
  const out = fs.mkdtempSync(path.join(os.tmpdir(), "story-ab-"));
  try {
    const env = { ...process.env };
    delete env.ANTHROPIC_API_KEY;
    const stdout = execFileSync(process.execPath, [path.join(root, "tools", "story-ab.js"), "--dry-run", "--inputs", "1,4", "--out", out], { env, encoding: "utf8" });
    assert.match(stdout, /2 istek x 3 sürüm = 6 çağrı/);
    assert.match(stdout, /çağrı yapılmadı/);
    const prompts = fs.readdirSync(path.join(out, "prompts")).sort();
    assert.equal(prompts.length, 6);
    assert.ok(prompts.includes("defne-3-sakin__v1.txt") && prompts.includes("mert-5-korkunc__v2long.txt"));
    assert.equal(fs.readdirSync(path.join(out, "raw")).length, 0, "dry-run sonuç dosyası yazmamalı");
    // Sıra no 4 (dizin 3): 3 % 3 = 0 → ilk iskelet türü. Eski sürümde iskelet türü yoktur.
    const long = fs.readFileSync(path.join(out, "prompts", "mert-5-korkunc__v2long.txt"), "utf8");
    assert.match(long, /İskelet türü: Üç deneme/);
    assert.match(long, /Her sayfa yaklaşık 150-190 kelime/); // 5 yaş, uzun profil
    const old = fs.readFileSync(path.join(out, "prompts", "mert-5-korkunc__v1.txt"), "utf8");
    assert.ok(!old.includes("İskelet türü"));
  } finally {
    fs.rmSync(out, { recursive: true, force: true });
  }
});

test("araç: anahtar yoksa gerçek çalıştırma çağrı yapmadan hata verir", () => {
  const out = fs.mkdtempSync(path.join(os.tmpdir(), "story-ab-"));
  try {
    const env = { ...process.env };
    delete env.ANTHROPIC_API_KEY;
    assert.throws(
      () => execFileSync(process.execPath, [path.join(root, "tools", "story-ab.js"), "--inputs", "1", "--arms", "v1", "--out", out], { env, encoding: "utf8", stdio: "pipe" }),
      (error) => /ANTHROPIC_API_KEY ayarlı değil/.test(String(error.stderr)) && error.status === 1
    );
  } finally {
    fs.rmSync(out, { recursive: true, force: true });
  }
});

// Gerçek Claude çağrısı yapmadan, çağrıdan sonraki tüm hattı (kayıt, kör okuma sayfaları, özet, devam etme,
// hata) sınamak için: sahte bir "@anthropic-ai/sdk" yükleyen küçük bir --require dosyası.
function writeFakeSdk(dir) {
  const file = path.join(dir, "fake-sdk.js");
  fs.writeFileSync(
    file,
    `
const Module = require("node:module");
const fs = require("node:fs");
const original = Module._load;
Module._load = function (request, ...rest) {
  if (request !== "@anthropic-ai/sdk") return original.call(this, request, ...rest);
  class Anthropic {
    constructor(opts) { fs.appendFileSync(process.env.STUB_LOG, JSON.stringify({ kind: "client", timeout: opts.timeout, maxRetries: opts.maxRetries, hasKey: !!opts.apiKey }) + "\\n"); }
    get beta() {
      return { messages: { create: async (params) => {
        const user = params.messages[0].content;
        fs.appendFileSync(process.env.STUB_LOG, JSON.stringify({ kind: "call", model: params.model, max_tokens: params.max_tokens, betas: params.betas, fallbacks: params.fallbacks, effort: params.output_config.effort, schemaKeys: Object.keys(params.output_config.format.schema.properties), systemStart: params.system.slice(0, 40), user }) + "\\n");
        if (process.env.STUB_FAIL && user.includes(process.env.STUB_FAIL)) throw new Error("sahte hata");
        const page = (n) => ({ page: n, text: "Sayfa" + n + " ilk cümle burada. Sonra ikinci cümle de geldi.\\n\\nÜçüncü cümle yeni paragrafta durdu.", scene_prompt: "scene " + n, companion_in_scene: true });
        const story = { character_description: "a child", companion_description: "a fox", pages: [1, 2, 3, 4].map(page) };
        if (params.output_config.format.schema.properties.plot_outline) story.plot_outline = "iskelet";
        return { stop_reason: "end_turn", usage: { input_tokens: 111, output_tokens: 222 }, content: [{ type: "text", text: JSON.stringify(story) }] };
      } } };
    }
  }
  return { Anthropic };
};
`
  );
  return file;
}

test("araç: sahte Claude ile uçtan uca — canlıyla aynı istek ayarları, kör okuma sayfası, özet, devam etme, hata, anahtar sızmaz", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "story-ab-e2e-"));
  try {
    const sdk = writeFakeSdk(dir);
    const out = path.join(dir, "out");
    const log = path.join(dir, "calls.log");
    const run = (extraEnv = {}) =>
      execFileSync(process.execPath, ["--require", sdk, path.join(root, "tools", "story-ab.js"), "--inputs", "1", "--out", out, "--concurrency", "1"], {
        env: { ...process.env, ANTHROPIC_API_KEY: "test-anahtar-sizmamali", STUB_LOG: log, ...extraEnv },
        encoding: "utf8",
      });
    const calls = () => fs.readFileSync(log, "utf8").trim().split("\n").map((l) => JSON.parse(l));

    // 1) İlk çalıştırma: v2long (Defne 3 yaş → "90-120") sahte hata verir, diğer ikisi biter.
    const stdout = run({ STUB_FAIL: "90-120" });
    assert.ok(!stdout.includes("test-anahtar-sizmamali"), "API anahtarı çıktıya yazılmamalı");
    assert.match(stdout, /HATA defne-3-sakin__v2long: sahte hata/);
    const first = calls();
    assert.equal(first.filter((c) => c.kind === "call").length, 3);
    for (const c of first.filter((c) => c.kind === "call")) {
      assert.equal(c.model, ab.productionModel(), "canlıdaki model");
      assert.equal(c.max_tokens, 16000);
      assert.deepEqual(c.betas, ["server-side-fallback-2026-07-01"]);
      assert.equal(c.fallbacks, "default");
      assert.equal(c.effort, "medium");
    }
    const withOutline = first.filter((c) => c.kind === "call" && c.schemaKeys.includes("plot_outline"));
    assert.equal(withOutline.length, 2, "yalnızca v2 ve v2long şemasında plot_outline var");
    assert.equal(first.find((c) => c.kind === "client").timeout, 150000);

    assert.deepEqual(fs.readdirSync(path.join(out, "raw")).sort(), ["defne-3-sakin__v1.json", "defne-3-sakin__v2.json"], "hatalı çağrı kayıt bırakmaz");
    const sheet = fs.readFileSync(path.join(out, "okuma", "defne-3-sakin.md"), "utf8");
    assert.match(sheet, /## Sürüm 1/);
    assert.match(sheet, /## Sürüm 3/);
    assert.match(sheet, /\(üretilemedi: sahte hata\)/);
    assert.match(sheet, /Tema: Hayvanlar, mekân: Orman/);
    assert.ok(!/v1|v2/.test(sheet), "okuma sayfası hangi sürüm olduğunu belli etmemeli");
    const key = JSON.parse(fs.readFileSync(path.join(out, "anahtar.json"), "utf8"));
    assert.deepEqual(Object.values(key["defne-3-sakin"]).sort(), ["v1", "v2", "v2long"]);
    const summary = fs.readFileSync(path.join(out, "ozet.md"), "utf8");
    assert.match(summary, /\| v1 \| 1 \|/);
    assert.match(summary, /hata: sahte hata/);
    assert.match(summary, /giriş 222, çıkış 444/);

    // 2) Aynı klasörle yeniden: biten ikisi atlanır, yalnızca hatalı olan yeniden denenir.
    const before = calls().filter((c) => c.kind === "call").length;
    const again = run();
    assert.match(again, /atlandı \(zaten var\): defne-3-sakin__v1/);
    assert.equal(calls().filter((c) => c.kind === "call").length, before + 1);
    assert.equal(fs.readdirSync(path.join(out, "raw")).length, 3);
    assert.ok(!/üretilemedi/.test(fs.readFileSync(path.join(out, "okuma", "defne-3-sakin.md"), "utf8")));
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

// ─── Ölçümler ───

const page = (text) => ({ text });

test("ölçüm: kısa cümle zinciri ve ortalama cümle uzunluğu", () => {
  const m = computeMetrics({ pages: [page("Koştu. Durdu. Baktı. Gördü. Sonra Defne uzun uzun güldü ve bahçeye doğru yürüdü.")], childName: "Defne" });
  assert.equal(m.sentences, 5);
  assert.equal(m.longestShortRun, 4);
  assert.equal(m.shortSentenceShare, 0.8);
  assert.equal(longestRun([1, 1, 0, 1], (x) => x === 1), 2);
});

test("ölçüm: ad geçen cümleler (ekli hâller dahil, başka sözcüğün parçası değil)", () => {
  const text = "Defne kapıyı açtı. Defne'nin gözleri parladı. Defneli bir şarkı değil. Sonra o yürüdü.";
  const m = computeMetrics({ pages: [page(text)], childName: "Defne" });
  assert.equal(m.sentences, 4);
  assert.equal(m.nameSentenceShare, 0.5);
  assert.equal(m.nameStarts, 2);
});

test("ölçüm: duygu etiketi göstergesi", () => {
  const m = computeMetrics({ pages: [page("Defne heyecanlandı. Çok mutlu oldu. Omuzları düştü.")], childName: "Defne" });
  assert.equal(m.emotionLabels, 2);
});

test("ölçüm: dersin cümleyle ilan edilmesi (A/B denemesinde eski kalıplar bunları kaçırıyordu)", () => {
  const stated = (text) => computeMetrics({ pages: [page(text)], childName: "Zeynep" }).moralStated;
  assert.equal(stated("Adil olmak, herkesi dinlemekmiş."), 1);
  assert.equal(stated("Cesaret, korkarken bile devam etmektir."), 1);
  assert.equal(stated("Paylaşmanın ne kadar önemli olduğunu anladı."), 1);
  assert.equal(stated("Demek ki şatoda nöbetçi yoktu."), 0, "sıradan bağlaç ders ilanı değildir");
  assert.equal(stated("Çil mışıl mışıl uyudu, Kıvrak yorgun yorgun baktı."), 0);
  assert.equal(stated("Hazine buydu: dostları!"), 0, "kısa özet cümleleri kalıpla yakalanamaz; metni okuyun");
});

test("ölçüm: yönerge terimi ve örnek metin sızıntısı", () => {
  const leak = computeMetrics({ pages: [page("Kirpi Diken, kabağı itti. İlk deneme tutmadı. Kirpiklerini kırpıştırdı.")], childName: "Ela" });
  assert.deepEqual(leak.exampleLeaks.sort(), ["Diken", "kabak", "kirpi"]);
  assert.deepEqual(leak.termLeaks, ["ilk deneme"]);
  // "kirpik" kirpi sayılmaz; "dikenli" Diken sayılmaz; seçilmiş kelime sızıntı değildir; "birikinti" sıradan bir sözcüktür.
  const clean = computeMetrics({ pages: [page("Kirpiklerini kırpıştırdı. Dikenli çalıya baktı. Kabak yuvarlandı. Su birikintisine bastı.")], childName: "Ela", selections: ["Kabak"] });
  assert.deepEqual(clean.exampleLeaks, []);
  assert.deepEqual(clean.termLeaks, []);
});

test("ölçüm: sayfa dengesi ve kelime sayıları", () => {
  const m = computeMetrics({ pages: [page("bir iki üç dört"), page("bir iki"), page("bir iki üç"), page("bir iki üç dört")], childName: "Defne" });
  assert.deepEqual(m.pageWords, [4, 2, 3, 4]);
  assert.equal(m.totalWords, 13);
  assert.equal(m.balance, 2);
});
