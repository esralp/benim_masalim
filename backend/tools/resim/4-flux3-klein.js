// FLUX 3 Klein. backend klasöründe:
//   node tools\resim\4-flux3-klein.js
const settings = { image_size: "square_hd", enable_safety_checker: true, enable_prompt_expansion: false };

const model = {
  id: "4-flux3-klein",
  name: "FLUX 3 Klein",
  safety: "açık (seviyesi seçilemiyor)",
  cost: { card: 0.009, page: 0.009 },
  card: (prompt) => ["blackforestlabs/flux-3/klein/text-to-image", { prompt, ...settings }],
  page: (prompt, reference) => [
    "blackforestlabs/flux-3/klein/edit-image",
    { prompt, image_urls: [reference], ...settings },
  ],
};

module.exports = model;
if (require.main === module) require("./ortak").run(model);
