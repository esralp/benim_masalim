// FLUX.2 dev. backend klasöründe:
//   node tools\resim\2-flux2-dev.js
const settings = { image_size: "square_hd", enable_safety_checker: true, enable_prompt_expansion: false };

const model = {
  id: "2-flux2-dev",
  name: "FLUX.2 dev",
  safety: "açık (seviyesi seçilemiyor)",
  cost: { card: 0.012, page: 0.024 }, // megapiksel başı 0,012 $; sayfada referans resim de sayılır
  card: (prompt) => ["fal-ai/flux-2", { prompt, ...settings }],
  page: (prompt, reference) => ["fal-ai/flux-2/edit", { prompt, image_urls: [reference], ...settings }],
};

module.exports = model;
if (require.main === module) require("./ortak").run(model);
