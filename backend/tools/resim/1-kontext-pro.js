// FLUX.1 Kontext pro (uygulamanın şu an kullandığı model). backend klasöründe:
//   node tools\resim\1-kontext-pro.js
const model = {
  id: "1-kontext-pro",
  name: "FLUX.1 Kontext pro",
  safety: "en sıkı (1)",
  cost: { card: 0.04, page: 0.04 }, // dolar, resim başı
  card: (prompt) => ["fal-ai/flux-pro/kontext/text-to-image", { prompt, aspect_ratio: "1:1", safety_tolerance: "1" }],
  page: (prompt, reference) => ["fal-ai/flux-pro/kontext", { prompt, image_url: reference, safety_tolerance: "1" }],
};

module.exports = model;
if (require.main === module) require("./ortak").run(model);
