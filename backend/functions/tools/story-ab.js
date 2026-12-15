#!/usr/bin/env node
// Masal promptu A/B denemesi: aynı sekiz isteği üç sürümle Claude'a gönderir, çıktıları yan yana okunacak
// biçimde klasöre yazar. ÜCRETLİ ÇAĞRI YAPAR: önce --dry-run ile ne yapılacağına bakın.
// Ayrıntılar: docs/hikaye-prompt-denemesi.md
//
// Sürümler: v1 = eski canlı talimat (tools/story_v1.js, arşiv), v2 = şu an canlıda olan story.js,
// v2long = story.js'in uzun uzunluk profili. Yeni bir prompt denerken onu story.js'e değil, kopyasına
// yazıp buraya yeni bir sürüm olarak ekleyin.
//
//   backend/functions klasöründe (cmd):
//     set ANTHROPIC_API_KEY=sk-ant-...        (kendi anahtarınız; betik onu hiçbir yere yazmaz)
//     node tools/story-ab.js --dry-run         (çağrı yapmaz; istemleri klasöre yazar)
//     node tools/story-ab.js --inputs 1 --arms v1,v2   (önce tek istekle deneyin)
//     node tools/story-ab.js                   (hepsi: 8 istek x 3 sürüm = 24 çağrı)
//
// Seçenekler:
//   --arms v1,v2,v2long        hangi sürümler (varsayılan hepsi)
//   --inputs 1,3,mert-5-korkunc   hangi istekler (sıra no ya da kimlik; varsayılan hepsi)
//   --out <klasör>             çıktı klasörü; var olan klasörde biten çağrılar atlanır (devam eder)
//   --concurrency <n>          aynı anda kaç çağrı (varsayılan 3)
//   --model <kimlik>           varsayılan: index.js'teki CLAUDE_MODEL
//   --yes                      40'tan çok çağrıya izin ver
//   --dry-run                  çağrı yapma

"use strict";

const fs = require("node:fs");
const path = require("node:path");

const live = require("../story"); // şu an canlıda olan (v2)
const v1 = require("./story_v1"); // arşivlenmiş eski canlı
const { validateStoryInput } = require("../validation");
const { pickAppearance, resolveCharacterDescription } = require("../appearance");
const { pickCompanionName } = require("../companion");
const { STORY_AB_INPUTS } = require("./story_ab_inputs");
const { computeMetrics } = require("./story_metrics");

const ARMS = {
  v1: {
    label: "Eski canlı (v1, tools/story_v1.js)",
    build: (input) => ({
      system: v1.SYSTEM_PROMPT,
      user: v1.buildUserPrompt(input),
      schema: withoutOutline(live.STORY_SCHEMA),
    }),
  },
  v2: {
    label: "Canlıdaki (story.js), standart uzunluk",
    build: (input, arc, extras = {}) => ({
      system: live.SYSTEM_PROMPT,
      user: live.buildUserPrompt(input, { arc, lengthProfile: "current", ...extras }),
      schema: live.STORY_SCHEMA,
    }),
  },
  v2long: {
    label: "Canlıdaki (story.js), uzun profil",
    build: (input, arc, extras = {}) => ({
      system: live.SYSTEM_PROMPT,
      user: live.buildUserPrompt(input, { arc, lengthProfile: "long", ...extras }),
      schema: live.STORY_SCHEMA,
    }),
  },
};

/** Eski sürümün şeması (plot_outline yok) = şu anki şemadan plot_outline çıkarılmış hâli. */
function withoutOutline(schema) {
  const copy = JSON.parse(JSON.stringify(schema));
  delete copy.properties.plot_outline;
  copy.required = copy.required.filter((k) => k !== "plot_outline");
  return copy;
}

function parseArgs(argv) {
  const opts = { arms: Object.keys(ARMS), inputs: null, out: null, concurrency: 3, model: null, yes: false, dryRun: false };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    const next = () => {
      if (i + 1 >= argv.length) throw new Error(`${a} için değer eksik`);
      return argv[++i];
    };
    if (a === "--arms") opts.arms = next().split(",").map((s) => s.trim()).filter(Boolean);
    else if (a === "--inputs") opts.inputs = next().split(",").map((s) => s.trim()).filter(Boolean);
    else if (a === "--out") opts.out = next();
    else if (a === "--concurrency") opts.concurrency = Math.max(1, parseInt(next(), 10) || 1);
    else if (a === "--model") opts.model = next();
    else if (a === "--yes") opts.yes = true;
    else if (a === "--dry-run") opts.dryRun = true;
    else throw new Error(`Bilinmeyen seçenek: ${a}`);
  }
  for (const arm of opts.arms) if (!ARMS[arm]) throw new Error(`Bilinmeyen sürüm: ${arm} (olanlar: ${Object.keys(ARMS).join(", ")})`);
  return opts;
}

function selectInputs(filter) {
  const all = STORY_AB_INPUTS.map((item, index) => ({ ...item, index }));
  if (!filter) return all;
  return filter.map((key) => {
    const found = /^\d+$/.test(key) ? all[Number(key) - 1] : all.find((x) => x.id === key);
    if (!found) throw new Error(`Bilinmeyen istek: ${key}`);
    return found;
  });
}

/** Canlıdaki modeli index.js'ten okur: denemede ayrı bir model kullanıp sonucu yanıltmayalım. */
function productionModel() {
  const src = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");
  const m = src.match(/const CLAUDE_MODEL = "([^"]+)"/);
  if (!m) throw new Error("index.js'te CLAUDE_MODEL bulunamadı; --model ile verin");
  return m[1];
}

// Küçük, tohumlu karıştırıcı: okuma sayfalarında sürüm sırası her istekte farklı ama tekrarlanabilir.
function mulberry32(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function shuffled(items, seed) {
  const rng = mulberry32(seed);
  const out = [...items];
  for (let i = out.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

async function pool(tasks, size) {
  let next = 0;
  async function worker() {
    while (next < tasks.length) {
      const task = tasks[next++];
      await task();
    }
  }
  await Promise.all(Array.from({ length: Math.min(size, tasks.length) }, worker));
}

// Canlıdaki callClaude (index.js) ile aynı istek ayarları.
async function callClaude(client, model, { system, user, schema }) {
  const started = Date.now();
  const response = await client.beta.messages.create({
    model,
    max_tokens: 16000,
    betas: ["server-side-fallback-2026-07-01"],
    fallbacks: "default",
    output_config: { effort: "medium", format: { type: "json_schema", schema } },
    system,
    messages: [{ role: "user", content: user }],
  });
  const text = response.content.find((b) => b.type === "text")?.text ?? "";
  return {
    seconds: +((Date.now() - started) / 1000).toFixed(1),
    stopReason: response.stop_reason,
    usage: { input: response.usage?.input_tokens ?? null, output: response.usage?.output_tokens ?? null },
    story: response.stop_reason === "end_turn" ? JSON.parse(text.normalize("NFC")) : null,
  };
}

function runName(inputId, arm) {
  return `${inputId}__${arm}`;
}

function readingSheet({ item, input, order, results }) {
  const lines = [];
  lines.push(`# ${item.id}`);
  lines.push("");
  lines.push(`Çocuk: ${input.childName}, ${input.childAge} yaş, ${input.childGender}. Tema: ${input.tema}, mekân: ${input.mekan}, görev: ${input.gorev}, ders: ${input.ders}, ton: ${input.ton}, mevsim: ${input.mevsim}, dost: ${input.dostKarakter}.`);
  lines.push("");
  lines.push("Sürümlerin hangisinin hangisi olduğu bilerek gizli (anahtar.json). Önce okuyun, sonra özete bakın.");
  order.forEach((arm, i) => {
    const r = results[arm];
    lines.push("");
    lines.push(`## Sürüm ${i + 1}`);
    if (!r?.pages) {
      lines.push(`(üretilemedi: ${r?.error ?? "sonuç yok"})`);
      return;
    }
    r.pages.forEach((p, k) => {
      lines.push("");
      lines.push(`### Sayfa ${k + 1}`);
      lines.push("");
      lines.push(p.text);
    });
    lines.push("");
    lines.push("- [ ] Akıcı, sesli okunur  - [ ] Olaylar birbirine bağlı  - [ ] Ders davranıştan anlaşılıyor  - [ ] Tona uygun  - [ ] Çocuğa uygun / güvenli");
    lines.push("- Notlar:");
  });
  return lines.join("\n") + "\n";
}

function summaryTable(rows) {
  const header = "| İstek | Sürüm | Kelime | Sayfa dengesi | Cümle/kelime | Kısa cümle % | Ad geçen cümle % | Duygu etiketi | Ders ilanı | Sızıntı | Giriş tok. | Çıkış tok. | sn |";
  const sep = "|---|---|---|---|---|---|---|---|---|---|---|---|---|";
  const body = rows.map((r) => {
    if (r.error) return `| ${r.inputId} | ${r.arm} | hata: ${r.error} |  |  |  |  |  |  |  |  |  |  |`;
    const m = r.metrics;
    const leaks = [...m.termLeaks, ...m.exampleLeaks].join(", ") || "-";
    return `| ${r.inputId} | ${r.arm} | ${m.totalWords} | ${m.balance} | ${m.avgSentenceWords} | ${Math.round(m.shortSentenceShare * 100)} | ${Math.round(m.nameSentenceShare * 100)} | ${m.emotionLabels} | ${m.moralStated} | ${leaks} | ${r.usage.input} | ${r.usage.output} | ${r.seconds} |`;
  });
  return [header, sep, ...body].join("\n");
}

/** v2 sürümlerinde Claude'un görünüm tarifini sunucunun seçimine uydurma sayısı. */
function lookLine(rows) {
  const checked = rows.filter((r) => r.lookFollowed !== null && r.lookFollowed !== undefined);
  if (!checked.length) return "Görünüm tarifi: kontrol edilecek v2 masalı yok.";
  const bad = checked.filter((r) => !r.lookFollowed).map((r) => `${r.inputId}__${r.arm}`);
  return `Görünüm tarifi (character_description): ${checked.length - bad.length}/${checked.length} masalda sunucunun seçtiği görünüm aynen yazıldı${bad.length ? `; yazılmayanlar (canlıda sunucunun tarifi kullanılırdı): ${bad.join(", ")}` : ""}.`;
}

/** v2 sürümlerinde Claude'un sunucunun verdiği dost adını kullanma sayısı. */
function nameLine(rows) {
  const checked = rows.filter((r) => r.nameFollowed !== null && r.nameFollowed !== undefined);
  if (!checked.length) return "Dost adı: kontrol edilecek v2 masalı yok.";
  const bad = checked.filter((r) => !r.nameFollowed).map((r) => `${r.inputId}__${r.arm}`);
  return `Dost adı: ${checked.length - bad.length}/${checked.length} masalda sunucunun verdiği ad kullanıldı${bad.length ? `; kullanılmayanlar: ${bad.join(", ")}` : ""}.`;
}

function averages(rows, arms) {
  const lines = ["| Sürüm | Çağrı | Ort. kelime | Ort. cümle/kelime | Ort. kısa cümle % | Ort. ad geçen cümle % | Toplam duygu etiketi | Toplam ders ilanı | Sızıntılı masal | Ort. çıkış tok. | Ort. sn |", "|---|---|---|---|---|---|---|---|---|---|---|"];
  for (const arm of arms) {
    const ok = rows.filter((r) => r.arm === arm && !r.error);
    if (!ok.length) {
      lines.push(`| ${arm} | 0 |  |  |  |  |  |  |  |  |  |`);
      continue;
    }
    const avg = (f) => +(ok.reduce((s, r) => s + f(r), 0) / ok.length).toFixed(1);
    const sum = (f) => ok.reduce((s, r) => s + f(r), 0);
    lines.push(
      `| ${arm} | ${ok.length} | ${avg((r) => r.metrics.totalWords)} | ${avg((r) => r.metrics.avgSentenceWords)} | ${avg((r) => r.metrics.shortSentenceShare * 100)} | ${avg((r) => r.metrics.nameSentenceShare * 100)} | ${sum((r) => r.metrics.emotionLabels)} | ${sum((r) => r.metrics.moralStated)} | ${ok.filter((r) => r.metrics.termLeaks.length || r.metrics.exampleLeaks.length).length} | ${avg((r) => r.usage.output)} | ${avg((r) => r.seconds)} |`
    );
  }
  return lines.join("\n");
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  const items = selectInputs(opts.inputs);
  const calls = items.length * opts.arms.length;
  if (calls > 40 && !opts.yes) throw new Error(`${calls} çağrı yapılacak; emin olduysanız --yes ekleyin`);

  const stamp = new Date().toISOString().replace(/[:.]/g, "-").slice(0, 19);
  const outDir = path.resolve(opts.out ?? path.join(__dirname, "out", `story-ab-${stamp}`));
  for (const sub of ["prompts", "raw", "okuma"]) fs.mkdirSync(path.join(outDir, sub), { recursive: true });

  // İstemleri her zaman klasöre yaz: dry-run'da asıl çıktı bunlardır, gerçek çalışmada kayıt içindir.
  const plan = [];
  for (const item of items) {
    const input = validateStoryInput(item.body);
    const arc = live.ARC_IDS[item.index % live.ARC_IDS.length];
    // Canlıdaki gibi her masala sunucu seçili bir görünüm ve dost adı verilir (burada tekrarlanabilir: v2 ve v2long aynısını alır).
    const appearance = pickAppearance(input.childGender, mulberry32(item.index + 1));
    const companionName = pickCompanionName(input.dostKarakter, input.childName, mulberry32(item.index + 101));
    for (const arm of opts.arms) {
      const built = ARMS[arm].build(input, arc, { appearance, companionName });
      fs.writeFileSync(path.join(outDir, "prompts", `${runName(item.id, arm)}.txt`), `=== SYSTEM ===\n${built.system}\n\n=== USER ===\n${built.user}\n`);
      plan.push({ item, input, arm, arc: arm === "v1" ? null : arc, appearance: arm === "v1" ? null : appearance, companionName: arm === "v1" ? null : companionName, built });
    }
  }

  console.log(`Çıktı klasörü: ${outDir}`);
  console.log(`${items.length} istek x ${opts.arms.length} sürüm = ${calls} çağrı (${opts.arms.join(", ")}).`);

  if (opts.dryRun) {
    for (const p of plan) {
      console.log(`  ${runName(p.item.id, p.arm)}  (iskelet: ${p.arc ?? "yok"}, sistem ${p.built.system.length} + istek ${p.built.user.length} karakter)`);
    }
    console.log("Dry-run: çağrı yapılmadı. İstemler prompts/ klasöründe.");
    return;
  }

  if (!process.env.ANTHROPIC_API_KEY) throw new Error("ANTHROPIC_API_KEY ayarlı değil (cmd: set ANTHROPIC_API_KEY=...). Çağrısız denemek için --dry-run kullanın.");
  const { Anthropic } = require("@anthropic-ai/sdk");
  const client = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY, timeout: 150_000, maxRetries: 1 });
  const model = opts.model ?? productionModel();
  console.log(`Model: ${model}`);

  const results = {}; // [inputId][arm] = {pages, error, ...}
  const rows = [];
  let done = 0;

  const tasks = plan.map((p) => async () => {
    const name = runName(p.item.id, p.arm);
    const rawPath = path.join(outDir, "raw", `${name}.json`);
    let record;
    try {
      if (fs.existsSync(rawPath)) {
        record = JSON.parse(fs.readFileSync(rawPath, "utf8"));
        console.log(`  atlandı (zaten var): ${name}`);
      } else {
        const r = await callClaude(client, model, p.built);
        record = { inputId: p.item.id, arm: p.arm, arc: p.arc, appearance: p.appearance, companionName: p.companionName, model, ...r };
        fs.writeFileSync(rawPath, JSON.stringify(record, null, 2));
        console.log(`  [${++done}/${calls}] ${name}  ${r.seconds} sn, çıkış ${r.usage.output} tok, ${r.stopReason}`);
      }
      if (!record.story) throw new Error(`yanıt tamamlanmadı (${record.stopReason})`);
      const balanced = live.balancePages(record.story.pages);
      const pages = balanced.pages.map((x) => ({ ...x }));
      results[p.item.id] ??= {};
      results[p.item.id][p.arm] = { pages };
      // Claude, sunucunun seçtiği görünümü tarife aynen yazdı mı? (Canlıda yazmazsa sunucunun tarifi kullanılır.)
      const lookFollowed = record.appearance ? !resolveCharacterDescription(record.story.character_description, record.appearance, p.input).usedFallback : null;
      // Claude dostun adını verildiği gibi kullandı mı?
      const nameFollowed = record.companionName ? pages.some((x) => x.text.includes(record.companionName)) : null;
      rows.push({
        inputId: p.item.id,
        arm: p.arm,
        lookFollowed,
        nameFollowed,
        usage: record.usage,
        seconds: record.seconds,
        metrics: computeMetrics({ pages, childName: p.input.childName, selections: [p.input.tema, p.input.mekan, p.input.gorev, p.input.ders, p.input.ton, p.input.mevsim, p.input.dostKarakter] }),
      });
    } catch (error) {
      const message = error instanceof Error ? error.message : String(error);
      console.log(`  HATA ${name}: ${message}`);
      results[p.item.id] ??= {};
      results[p.item.id][p.arm] = { error: message };
      rows.push({ inputId: p.item.id, arm: p.arm, error: message });
    }
  });

  await pool(tasks, opts.concurrency);

  const key = {};
  for (const item of items) {
    const input = validateStoryInput(item.body);
    const order = shuffled(opts.arms, item.index + 1);
    key[item.id] = Object.fromEntries(order.map((arm, i) => [`Sürüm ${i + 1}`, arm]));
    fs.writeFileSync(path.join(outDir, "okuma", `${item.id}.md`), readingSheet({ item, input, order, results: results[item.id] ?? {} }));
  }
  fs.writeFileSync(path.join(outDir, "anahtar.json"), JSON.stringify(key, null, 2));

  rows.sort((a, b) => a.inputId.localeCompare(b.inputId) || a.arm.localeCompare(b.arm));
  const totalIn = rows.reduce((s, r) => s + (r.usage?.input ?? 0), 0);
  const totalOut = rows.reduce((s, r) => s + (r.usage?.output ?? 0), 0);
  const summary = [
    `# Özet (${stamp})`,
    "",
    "Sürümler: " + opts.arms.map((a) => `**${a}** = ${ARMS[a].label}`).join(", "),
    "",
    "Bu sayılar GÖSTERGEDİR; hüküm için okuma/ klasöründeki metinleri okuyun.",
    "",
    "## Sürüm ortalamaları",
    "",
    averages(rows, opts.arms),
    "",
    "## Tek tek",
    "",
    summaryTable(rows),
    "",
    lookLine(rows),
    "",
    nameLine(rows),
    "",
    `Toplam token (bu çalıştırmada): giriş ${totalIn}, çıkış ${totalOut}. Parasal karşılığı için Anthropic konsolundaki kullanım ve fiyat sayfasına bakın.`,
    "",
  ].join("\n");
  fs.writeFileSync(path.join(outDir, "ozet.md"), summary);

  console.log("");
  console.log(averages(rows, opts.arms));
  console.log("");
  console.log(`Bitti. Önce ${path.join(outDir, "okuma")} klasöründeki metinleri okuyun, sonra ozet.md ve anahtar.json'a bakın.`);
}

if (require.main === module) {
  main().catch((error) => {
    console.error(`Hata: ${error.message}`);
    process.exit(1);
  });
}

module.exports = { ARMS, withoutOutline, parseArgs, selectInputs, shuffled, productionModel };
