// Masal hakları: kurallar ve hesaplar. Firebase'e bağımlı olmayan SAF fonksiyonlar; bu yüzden
// `npm test` ile gerçek Firebase olmadan, saat elle verilerek test edilebilir (test/credits.test.js).
//
// KURALLAR
// 1. Hoş geldin hediyesi: uygulamayı bir cihaza İLK kez yükleyen herkese 3 ücretsiz masal.
//    Cihaz, Android kimliğinden türetilen bir hesapla tanınır (bkz. identity.js); uygulamayı silip
//    yeniden yüklemek hediyeyi YENİLEMEZ.
// 2. Aylık ücretsiz masal: hesabın açıldığı (uygulamanın ilk kullanıldığı) günden 1 ay sonra başlar;
//    her aylık dönemde 1 ücretsiz masal. Birikmez: kullanılmayan ayın hakkı sonraki aya geçmez.
//    Dönemler hesabın açıldığı güne bağlıdır: 15 Ocak'ta açılan hesabın dönemleri 15 Şubat,
//    15 Mart... günlerinde başlar (31 Ocak → 28/29 Şubat gibi ayın son gününe yuvarlanır).
// 3. Satın alınan masallar: Google Play'den alınır (bkz. play.js); kullanılana kadar durur.
//
// Harcama sırası: önce süresi dolacak olan (bu ayın ücretsiz masalı), sonra hoş geldin hediyesi,
// en son satın alınan masal. Böylece kullanıcı hiçbir zaman hakkını boşa kaybetmez.

const WELCOME_CREDITS = 3;

/**
 * Satın alınabilen masal paketleri: Play Console'daki ürün kimliği → verdiği masal hakkı.
 * Kimlikler ve sayılar uygulamadaki `kStoryPacks` (frontend/lib/services/credits_service.dart) ile aynı
 * olmalı. Fiyatlar Play Console'dadır (kodda fiyat yoktur); her ürün tek seferde 1 adet satılır.
 */
const PRODUCTS = Object.freeze({ masal_1: 1, masal_5: 5, masal_10: 10, masal_30: 30 });

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * UTC takviminde [ms] anına [months] ay ekler. Hedef ayda o gün yoksa ayın son gününe yuvarlanır
 * (31 Ocak + 1 ay = 28/29 Şubat). Saat, dakika ve saniye korunur.
 */
function addMonthsUtc(ms, months) {
  const d = new Date(ms);
  const y = d.getUTCFullYear();
  const m = d.getUTCMonth() + months;
  const targetYear = y + Math.floor(m / 12);
  const targetMonth = ((m % 12) + 12) % 12;
  const lastDay = new Date(Date.UTC(targetYear, targetMonth + 1, 0)).getUTCDate();
  const day = Math.min(d.getUTCDate(), lastDay);
  return Date.UTC(
    targetYear,
    targetMonth,
    day,
    d.getUTCHours(),
    d.getUTCMinutes(),
    d.getUTCSeconds(),
    d.getUTCMilliseconds()
  );
}

/**
 * Şu an hangi aylık dönemdeyiz? 0 = ilk ay (henüz aylık hak yok), 1 = birinci ayın dolduğu dönem...
 * Dönem k, [hesap + k ay, hesap + (k+1) ay) aralığıdır.
 */
function monthlyPeriodIndex(createdAtMs, nowMs) {
  if (!(nowMs > createdAtMs)) return 0;
  // Yaklaşık tahminden başlayıp düzelt (ay uzunlukları farklı).
  const approx = Math.floor((nowMs - createdAtMs) / (31 * DAY_MS));
  let k = Math.max(0, approx);
  while (addMonthsUtc(createdAtMs, k + 1) <= nowMs) k++;
  while (k > 0 && addMonthsUtc(createdAtMs, k) > nowMs) k--;
  return k;
}

/** Yeni bir hesabın başlangıç hali. */
function newAccount(nowMs) {
  return {
    createdAtMs: nowMs,
    welcomeLeft: WELCOME_CREDITS,
    paidCredits: 0,
    monthlyClaimedPeriod: 0,
    generatedCount: 0,
    refundedCount: 0,
    // Hakkı harcandıktan SONRA iade edilen satın almaların açığı (bkz. ledger.js, applyVoidedPurchases).
    refundDebt: 0,
  };
}

function nonNegInt(v) {
  return Number.isInteger(v) && v > 0 ? v : 0;
}

/**
 * Hesabın şu anki hak durumu (uygulamaya gösterilen bilgi).
 * - monthlyAvailable: bu dönemin ücretsiz masalı kullanılabilir mi
 * - nextMonthlyAtMs: bir SONRAKİ ücretsiz masalın açılacağı an (şu an hazırsa, bundan sonrakinin)
 */
function creditState(account, nowMs) {
  const period = monthlyPeriodIndex(account.createdAtMs, nowMs);
  const claimed = Number.isInteger(account.monthlyClaimedPeriod) ? account.monthlyClaimedPeriod : 0;
  const monthlyAvailable = period >= 1 && claimed < period;
  const nextMonthlyAtMs = addMonthsUtc(account.createdAtMs, Math.max(period + 1, 1));
  const welcomeLeft = nonNegInt(account.welcomeLeft);
  const paidCredits = nonNegInt(account.paidCredits);
  return {
    welcomeLeft,
    paidCredits,
    monthlyAvailable,
    period,
    nextMonthlyAtMs,
    total: (monthlyAvailable ? 1 : 0) + welcomeLeft + paidCredits,
  };
}

/** Bir masal için hangi hak harcanacak? Hak yoksa null. */
function chooseCredit(state) {
  if (state.monthlyAvailable) return "monthly";
  if (state.welcomeLeft > 0) return "welcome";
  if (state.paidCredits > 0) return "paid";
  return null;
}

/**
 * Hakkı harca: hesabın değişen alanlarını döner. [kind] chooseCredit'ten gelmeli.
 * `claim` iade sırasında aynı hakkı geri vermek için saklanır.
 */
function consumeCredit(account, kind, nowMs) {
  const state = creditState(account, nowMs);
  if (chooseCredit(state) === null) throw new Error("Harcanacak hak yok");
  switch (kind) {
    case "monthly":
      if (!state.monthlyAvailable) throw new Error("Aylık hak kullanılamaz");
      return {
        update: { monthlyClaimedPeriod: state.period, generatedCount: (account.generatedCount || 0) + 1 },
        claim: { kind, period: state.period, previousPeriod: account.monthlyClaimedPeriod || 0 },
      };
    case "welcome":
      if (state.welcomeLeft <= 0) throw new Error("Hoş geldin hakkı kalmadı");
      return {
        update: { welcomeLeft: state.welcomeLeft - 1, generatedCount: (account.generatedCount || 0) + 1 },
        claim: { kind },
      };
    case "paid":
      if (state.paidCredits <= 0) throw new Error("Satın alınmış hak yok");
      return {
        update: { paidCredits: state.paidCredits - 1, generatedCount: (account.generatedCount || 0) + 1 },
        claim: { kind },
      };
    default:
      throw new Error(`Bilinmeyen hak türü: ${kind}`);
  }
}

/**
 * Masal üretilemediyse harcanan hakkı GERİ VER. [claim] consumeCredit'ten gelir.
 * Aylık hak yalnızca o dönem hâlâ "kullanıldı" görünüyorsa geri verilir (dönem değiştiyse zaten
 * yeni dönemin hakkı açılmıştır; eski dönem iade edilmez, kullanıcı bir şey kaybetmez).
 */
function refundCredit(account, claim) {
  const generatedCount = Math.max(0, (account.generatedCount || 0) - 1);
  switch (claim.kind) {
    case "monthly":
      if (account.monthlyClaimedPeriod === claim.period) {
        return { monthlyClaimedPeriod: claim.previousPeriod, generatedCount };
      }
      return { generatedCount };
    case "welcome":
      return { welcomeLeft: Math.min(WELCOME_CREDITS, nonNegInt(account.welcomeLeft) + 1), generatedCount };
    case "paid":
      return { paidCredits: nonNegInt(account.paidCredits) + 1, generatedCount };
    default:
      return {};
  }
}

/** Uygulamaya gönderilen hak bilgisi (JSON). */
function publicCredits(state) {
  return {
    total: state.total,
    welcomeLeft: state.welcomeLeft,
    welcomeTotal: WELCOME_CREDITS,
    paidCredits: state.paidCredits,
    monthlyAvailable: state.monthlyAvailable,
    nextMonthlyAt: new Date(state.nextMonthlyAtMs).toISOString(),
  };
}

module.exports = {
  WELCOME_CREDITS,
  PRODUCTS,
  addMonthsUtc,
  monthlyPeriodIndex,
  newAccount,
  creditState,
  chooseCredit,
  consumeCredit,
  refundCredit,
  publicCredits,
};
