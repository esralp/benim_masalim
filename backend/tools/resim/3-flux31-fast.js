// FLUX 3.1 Fast. backend klasöründe:
//   node tools\resim\3-flux31-fast.js
const settings = { resolution: "1k", aspect_ratio: "1:1", safety_tolerance: 0, enable_prompt_expansion: false };

const model = {
  id: "3-flux31-fast",
  name: "FLUX 3.1 Fast",
  safety: "en sıkı (0)",
  cost: { card: 0.015, page: 0.015 },
  card: (prompt) => ["blackforestlabs/flux-3.1/fast/text-to-image", { prompt, ...settings }],
  page: (prompt, reference) => [
    "blackforestlabs/flux-3.1/fast/edit-image",
    { prompt, image_urls: [reference], ...settings },
  ],
};

module.exports = model;
if (require.main === module) require("./ortak").run(model);
