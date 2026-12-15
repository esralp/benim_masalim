// Resim denemesinin ortak kısmı. Doğrudan çalıştırılmaz; 1-..., 2-..., 3-..., 4-... dosyaları kullanır.
// DİKKAT: gerçek fal.ai isteği atar ve fal bakiyesinden para harcar.
// Anahtar Firebase'den (FAL_API_KEY) okunur, hiçbir yere yazdırılmaz.
// Klasör `functions` dışında olduğu için yayımlanmaz.

const fs = require("fs");
const path = require("path");
const { execSync } = require("child_process");
// Gerçek sunucudaki çizim istemleri kullanılır: görülen sonuç uygulamadakine yakın olsun.
const { cardPrompt, referencedPagePrompt, IMAGE_DATA_URI, MAX_IMAGE_CHARS } = require("../../functions/images");
const { HERO, CHARACTERS, PAGES } = require("./masal");

const OUT_DIR = path.join(__dirname, "cikti");
const TL_PER_USD = 51;

function readKey() {
  let key;
  try {
    key = (
      // DENEME_SAHTE_ANAHTAR yalnızca ağa çıkmayan sınama içindir; normalde anahtar Firebase'den gelir.
      process.env.DENEME_SAHTE_ANAHTAR ||
      execSync("firebase functions:secrets:access FAL_API_KEY", {
        cwd: path.join(__dirname, "..", ".."),
        stdio: ["ignore", "pipe", "ignore"],
        encoding: "utf8",
      })
    ).trim();
  } catch {
    // Hatanın kendisi yazdırılmaz: çıktısında anahtar olabilir.
    throw new Error("Anahtar Firebase'den okunamadı. Önce `firebase login --reauth` çalıştırın.");
  }
  if (!key || /\s/.test(key)) throw new Error("FAL_API_KEY beklenen biçimde değil.");
  return key;
}

async function draw([endpoint, body], key) {
  const started = Date.now();
  const res = await fetch(`https://fal.run/${endpoint}`, {
    method: "POST",
    headers: { Authorization: `Key ${key}`, "content-type": "application/json", "X-Fal-Store-IO": "0" },
    body: JSON.stringify({ output_format: "jpeg", sync_mode: true, ...body }),
    signal: AbortSignal.timeout(180_000),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}: ${(await res.text()).slice(0, 300)}`);
  const data = await res.json();
  if (data?.has_nsfw_concepts?.[0] === true) throw new Error("güvenlik filtresine takıldı");
  const url = data?.images?.[0]?.url;
  if (typeof url !== "string") throw new Error("cevapta resim yok");
  const bytes = url.startsWith("data:")
    ? Buffer.from(url.slice(url.indexOf(",") + 1), "base64")
    : Buffer.from(await (await fetch(url)).arrayBuffer());
  return {
    url,
    bytes,
    seconds: (Date.now() - started) / 1000,
    // Sunucu yalnızca belirli boyuttaki veri adresini kabul eder (images.js).
    serverAccepts: IMAGE_DATA_URI.test(url) && url.length <= MAX_IMAGE_CHARS,
  };
}

const escapeHtml = (text) => String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const money = (usd) => `${usd.toFixed(3)} $ (${(usd * TL_PER_USD).toFixed(1)} TL)`;

const STYLE = `<meta charset="utf-8"><style>body{font-family:sans-serif;margin:20px}
table{border-collapse:collapse;width:100%}td,th{border:1px solid #ccc;padding:8px;vertical-align:top;font-size:14px}
img{width:100%;cursor:zoom-in}</style>
<script>addEventListener("click", (e) => e.target.tagName === "IMG" && window.open(e.target.src));</script>`;

const totals = (result) => {
  const drawn = result.items.filter((i) => i.ok);
  return {
    cost: drawn.reduce((sum, i) => sum + i.cost, 0),
    seconds: drawn.reduce((sum, i) => sum + i.seconds, 0),
    count: drawn.length,
  };
};

const summary = (result) => {
  const { cost, seconds, count } = totals(result);
  return `${count}/${PAGES.length + 1} resim · toplam ${seconds.toFixed(0)} sn · tahmini ${money(cost)}<br>güvenlik filtresi: ${result.safety}`;
};

const cell = (item, folder) => {
  if (!item) return "-";
  if (!item.ok) return `olmadı: ${escapeHtml(item.error)}`;
  const warning = item.serverAccepts ? "" : "<br><b>UYARI: sunucu bu biçimi kabul etmez</b>";
  return `<img src="${folder}${item.file}"><br>${item.seconds.toFixed(1)} sn${warning}`;
};

/** Tek modelin sayfası: her resmin yanında masalın o sayfası. */
function writeModelPage(dir, result) {
  const rows = [
    `<tr><td width="45%">${cell(result.items[0], "")}</td><td><b>Karakter kartı</b></td></tr>`,
    ...PAGES.map(
      (page, i) =>
        `<tr><td>${cell(result.items[i + 1], "")}</td><td><b>${i + 1}. sayfa</b><p>${escapeHtml(page.text)}</p></td></tr>`
    ),
  ];
  const file = path.join(dir, "sonuc.html");
  fs.writeFileSync(
    file,
    `<!doctype html>${STYLE}<title>${result.name}</title><h2>${result.name} — ${HERO.name}, ${HERO.age} yaş</h2>
<p>${summary(result)}</p><table>${rows.join("")}</table>`
  );
  return file;
}

/** Şimdiye kadar çalıştırılan bütün modeller yan yana. */
function writeComparison() {
  const rows = fs
    .readdirSync(OUT_DIR)
    .sort()
    .filter((id) => fs.existsSync(path.join(OUT_DIR, id, "sonuc.json")))
    .map((id) => {
      const result = JSON.parse(fs.readFileSync(path.join(OUT_DIR, id, "sonuc.json"), "utf8"));
      const cells = Array.from({ length: PAGES.length + 1 }, (_, i) => `<td>${cell(result.items[i], `${id}/`)}</td>`);
      return `<tr><th>${result.name}<br><small>${summary(result)}</small></th>${cells.join("")}</tr>`;
    });
  const headers = ["Karakter kartı", ...PAGES.map((_, i) => `${i + 1}. sayfa`)].map((t) => `<th>${t}</th>`);
  const file = path.join(OUT_DIR, "karsilastirma.html");
  fs.writeFileSync(
    file,
    `<!doctype html>${STYLE}<title>Karşılaştırma</title><table style="table-layout:fixed">
<tr><th>Model</th>${headers.join("")}</tr>${rows.join("")}</table>`
  );
  return file;
}

async function runModel(model) {
  const key = readKey();
  const dir = path.join(OUT_DIR, model.id);
  fs.mkdirSync(dir, { recursive: true });
  console.log(`\n${model.name}`);

  const result = { name: model.name, safety: model.safety, items: [] };
  const attempt = async (file, label, request, cost) => {
    // Aynı model yeniden çalıştırılırsa eski resim yeni sonuç sanılmasın.
    fs.rmSync(path.join(dir, file), { force: true });
    try {
      const { url, bytes, seconds, serverAccepts } = await draw(request, key);
      fs.writeFileSync(path.join(dir, file), bytes);
      console.log(`  ${label}: ${seconds.toFixed(1)} sn`);
      result.items.push({ ok: true, file, seconds, serverAccepts, cost });
      return url;
    } catch (error) {
      console.log(`  ${label}: OLMADI - ${error.message}`);
      result.items.push({ ok: false, error: error.message });
      return null;
    }
  };

  const card = await attempt("0-kart.jpg", "karakter kartı", model.card(cardPrompt(CHARACTERS)), model.cost.card);
  if (card) {
    for (const [i, page] of PAGES.entries()) {
      const prompt = referencedPagePrompt({ ...CHARACTERS, ...page });
      await attempt(`sayfa${i + 1}.jpg`, `sayfa ${i + 1}`, model.page(prompt, card), model.cost.page);
    }
  }

  fs.writeFileSync(path.join(dir, "sonuc.json"), JSON.stringify(result, null, 2));
  const page = writeModelPage(dir, result);
  const comparison = writeComparison();

  const { cost, count } = totals(result);
  console.log(`\n${count} resim çizildi, tahmini harcama ${money(cost)}`);
  console.log(`Bu modelin sonucu : ${page}`);
  console.log(`Hepsi yan yana    : ${comparison}`);
  if (process.platform === "win32" && process.stdout.isTTY) execSync(`start "" "${page}"`);
}

function run(model) {
  runModel(model).catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
}

module.exports = { run, readKey, draw, escapeHtml, money, STYLE, OUT_DIR };
