// İade eşitleme: Google'ın iade listesini (voided purchases) okuyup, iade edilen satın almalardan gelen hakları
// geri alır ya da borç yazar (bkz. ledger.js, applyVoidedPurchases).
//
// KATMANLAR ("satın al, iade et, hakkı yine de kullan" açığına karşı)
//  1. Zamanlanmış kontrol (`runScheduled`, index.js → syncVoidedPurchases): her 15 dakikada bir.
//  2. Harcamadan hemen önce kontrol (`beforeSpend`): yakın zamanda satın alma yapmış bir hesap, satın alınmış hakkıyla
//     masal yazdırmak üzereyse, hak ayrılmadan önce liste hemen okunur. İade zamanlayıcıyı beklemez; geriye yalnızca
//     Google'ın iadeyi listeye düşürme gecikmesi kalır.
//  3. Hak zaten harcandıktan SONRA gelen iade: masal geri alınamaz; harcanan kısım satın alma kaydına yazılır ve
//     günlüğe UYARI düşer. İstenirse (collectRefundDebt, varsayılan KAPALI; Kullanım Koşulları'nda yazılı olmalı) ayrıca
//     hesaba borç yazılır ve sonraki satın alma önce borcu kapatır (ledger.js).
//  4. Her iade hesapta sayılır (refundedCount).
//
// Harcama öncesi kontrol ASLA masalı engellemek için hata fırlatmaz: Google'a ulaşılamazsa masal yazılır (zamanlanmış
// kontrol ve borç katmanı yine korur). Yoksa Google'ın bir aksaklığı ödeme yapmış kullanıcıyı durdurur.
//
// `ledger`, `play`, `hashToken`, `logger` ve saat dışarıdan verilir; testlerde gerçek ağ kullanılmaz.

const DAY_MS = 24 * 60 * 60 * 1000;

function createRefundSync({
  ledger,
  play,
  hashToken,
  logger,
  now = () => Date.now(),
  // Google, kaydın "iade edildi olarak görüldüğü" zamana göre süzer; listeye geç düşen bir iade kaçmasın diye geniş
  // pencere okunur. Çakışan pencereler zararsızdır (aynı iade ikinci kez uygulanmaz).
  windowMs = 3 * DAY_MS,
  // Harcama öncesi kontroller arasındaki en kısa süre (Google API kotasını korur): bu sürede bir kontrol yapıldıysa
  // yenisi başlatılmaz, o kontrol zaten güncel listeyi okumuştur.
  minGapMs = 20_000,
  // Harcama öncesi kontrol en çok bu kadar beklenir; sonra masal yine de yazılır.
  maxWaitMs = 4_000,
}) {
  let inFlight = null;
  let lastStartMs = -Infinity;

  /** Listeyi okuyup uygular. Hata fırlatabilir. */
  async function syncNow() {
    const voided = await play.listVoidedPurchases(now() - windowMs);
    const stats = {};
    const applied = await ledger.applyVoidedPurchases(voided, hashToken, stats);
    return {
      seen: voided.length,
      applied,
      removed: stats.removed || 0,
      unrecovered: stats.unrecovered || 0,
      owed: stats.owed || 0,
    };
  }

  function report(result, source) {
    logger.info("İadeler kontrol edildi", { seen: result.seen, applied: result.applied, source });
    if (result.unrecovered > 0) {
      logger.warn("İade edilen satın almanın hakkı zaten harcanmıştı (geri alınamadı)", {
        unrecoveredCredits: result.unrecovered,
        removedCredits: result.removed,
        debtWritten: result.owed,
        source,
      });
    }
  }

  const failure = (message, e) => logger.error(message, { kind: e?.kind, status: e?.status, message: e?.message });

  /** Zamanlanmış kontrol (hata fırlatmaz). */
  async function runScheduled() {
    try {
      report(await syncNow(), "schedule");
    } catch (e) {
      failure("İadeler kontrol edilemedi", e);
    }
  }

  /**
   * Masal hakkı ayrılmadan ÖNCE çağrılır. Hesap satın alınmış hakla (yakın zamanlı satın alma) masal yazacaksa
   * iade listesini hemen okur. Aynı anda gelen istekler tek bir kontrolü paylaşır. Hata fırlatmaz.
   */
  async function beforeSpend(accountId) {
    let timer;
    try {
      if (!(await ledger.needsRefundCheck(accountId))) return;
      if (!inFlight) {
        if (now() - lastStartMs < minGapMs) return;
        lastStartMs = now();
        inFlight = syncNow()
          .then(
            (result) => report(result, "spend"),
            (e) => failure("Harcama öncesi iade kontrolü yapılamadı", e)
          )
          .finally(() => {
            inFlight = null;
          });
      }
      const patience = new Promise((resolve) => {
        timer = setTimeout(resolve, maxWaitMs);
      });
      await Promise.race([inFlight, patience]);
    } catch (e) {
      failure("Harcama öncesi iade kontrolü yapılamadı", e);
    } finally {
      clearTimeout(timer);
    }
  }

  return { syncNow, runScheduled, beforeSpend };
}

module.exports = { createRefundSync };
