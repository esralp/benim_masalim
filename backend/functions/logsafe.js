/**
 * Günlüğe (Cloud Logging) ham içerik yazmamak için.
 *
 * Modelin ürettiği masal metni, masal başlığı ve çocuğun adı kişisel veridir; hata ayıklarken
 * bile günlüklere yazılmamalı. Bu yardımcı yalnızca içeriğin ŞEKLİNİ döndürür (tür, uzunluk,
 * anahtar adları); içeriğin kendisini asla.
 */
function shapeOf(value) {
  if (typeof value === "string") return { type: "string", length: value.length };
  if (Array.isArray(value)) return { type: "array", length: value.length };
  if (value && typeof value === "object") {
    return { type: "object", keys: Object.keys(value).slice(0, 20).map((k) => k.slice(0, 40)) };
  }
  return { type: value === null ? "null" : typeof value };
}

module.exports = { shapeOf };
