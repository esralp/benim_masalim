// Resim bileti: masal yazılınca sunucu sahne tariflerini MÜHÜRLEYİP telefona verir; telefon her sayfanın
// resmini isterken bileti geri gönderir.
//
// Neden: tarifler sunucuda saklanmasın (masal içeriği tutmuyoruz) ama telefon da resim tarifi
// YAZAMASIN. Yazabilseydi resim anahtarımızla istediği görseli, güvenlik kurallarımız olmadan
// çizdirebilirdi. Mühür (HMAC) bozulursa bilet reddedilir.
//
// Anahtar, cihaz hesap anahtarından (ACCOUNT_ID_SALT) bu iş için AYRI türetilir; yeni bir gizli anahtar
// kurmak gerekmez.

const crypto = require("node:crypto");

const KEY_CONTEXT = "benim-masalim/image-ticket/v1";
const MAX_TICKET_CHARS = 20_000;

class TicketError extends Error {
  /** [kind]: "invalid" (bozuk ya da bizim değil) | "expired" (süresi dolmuş). */
  constructor(kind) {
    super(`Resim bileti: ${kind}`);
    this.kind = kind;
  }
}

const keyFrom = (secret) => crypto.createHmac("sha256", secret).update(KEY_CONTEXT).digest();
const signature = (body, secret) => crypto.createHmac("sha256", keyFrom(secret)).update(body).digest("base64url");

function sealTicket(payload, secret) {
  const body = Buffer.from(JSON.stringify(payload), "utf8").toString("base64url");
  return `${body}.${signature(body, secret)}`;
}

/** Mührü doğrular ve içeriği döner; sorun varsa TicketError fırlatır. */
function openTicket(token, secret, nowMs = Date.now()) {
  if (typeof token !== "string" || token.length > MAX_TICKET_CHARS) throw new TicketError("invalid");
  const [body, mac, extra] = token.split(".");
  if (!body || !mac || extra !== undefined) throw new TicketError("invalid");
  const expected = Buffer.from(signature(body, secret));
  const given = Buffer.from(mac);
  if (given.length !== expected.length || !crypto.timingSafeEqual(given, expected)) throw new TicketError("invalid");
  let payload;
  try {
    payload = JSON.parse(Buffer.from(body, "base64url").toString("utf8"));
  } catch {
    throw new TicketError("invalid");
  }
  if (payload?.v !== 1 || !Array.isArray(payload.s)) throw new TicketError("invalid");
  if (!(payload.e > nowMs)) throw new TicketError("expired");
  return payload;
}

module.exports = { TicketError, sealTicket, openTicket };
