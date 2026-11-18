// Günlük kota "günü" Türkiye saatine göre belirlenir: kotalar gece yarısı
// (TR) sıfırlanır. Eskiden UTC kullanılıyordu ve sıfırlanma Türkiye'de
// sabah 03:00'e denk geliyordu.

const TURKEY_DAY = new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Istanbul" });

/** Ör. "2026-11-18" (Europe/Istanbul takvimine göre). */
function dayKey(now = new Date()) {
  return TURKEY_DAY.format(now);
}

module.exports = { dayKey };
