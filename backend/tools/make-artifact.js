// Kaynak HTML'den (gizlilik.html, kullanim-kosullari.html) Claude Artifact'e yayınlanacak sayfayı üretir.
// Artifact yayınlanırken sayfa kendiliğinden <!doctype><html><head><body> iskeletine sarılır; bu yüzden
// yayınlanan dosya yalnızca başlık, stiller, içerik ve betikten oluşur. Metin her zaman kaynakta düzenlenir.
//
// Kullanım: node make-artifact.js <kaynak.html> <çıktı.html>
const fs = require("node:fs");

const [src, out] = process.argv.slice(2);
if (!src || !out) {
  console.error("Kullanım: node make-artifact.js <kaynak.html> <çıktı.html>");
  process.exit(1);
}
const html = fs.readFileSync(src, "utf8");
const between = (start, end) => {
  const a = html.indexOf(start);
  const b = html.indexOf(end, a);
  if (a < 0 || b < 0) throw new Error(`Bulunamadı: ${start} … ${end}`);
  return html.slice(a, b + end.length);
};

const title = between("<title>", "</title>");
const links = html.match(/<link [^>]+>/g).join("\n");
const style = between("<style>", "</style>");
const body = between('<div class="wrap">', "</script>");

fs.writeFileSync(
  out,
  [title, '<meta name="claude:viewport-fit-sides" content="cover">', links, style, "", body, ""].join("\n"),
  "utf8"
);
console.log(`${out} yazıldı`);
