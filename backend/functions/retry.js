// fal.ai çağrıları için yeniden deneme + iptal mantığı. `fetch` dışarıdan
// verilebildiği için gerçek ağ olmadan test edilebilir (bkz. test/retry.test.js).

const logger = require("firebase-functions/logger");

/**
 * Sadece GEÇİCİ hatalarda (ağ hatası, deneme zaman aşımı, 408, 429, 5xx) kısa
 * bir bekleme sonrası tekrar dener. Kalıcı hatalarda (401 yetkisiz, 402 kredi
 * yok, 422 uygunsuz istek...) tekrar denemek sadece zaman ve para kaybıdır.
 *
 * `signal` iptal edilirse (süre sınırı ya da kardeş istek hata verdi) hemen
 * bırakır: iade edilmiş bir masal için boşuna ücret ödemeyiz.
 *
 * Başarıda `Response`, başarısızlıkta son hata metniyle `Error` fırlatır.
 * Dışarıdan iptal edildiyse özgün iptal hatasını fırlatır.
 */
async function fetchWithRetry(
  url,
  options,
  { signal, retries = 1, delayMs = 2000, timeoutMs = 60_000, fetchImpl = fetch } = {}
) {
  let lastError = "";
  for (let attempt = 0; attempt <= retries; attempt++) {
    if (signal?.aborted) throw new Error("İstek iptal edildi");

    let retryable = true;
    try {
      const attemptSignal = AbortSignal.any([AbortSignal.timeout(timeoutMs), ...(signal ? [signal] : [])]);
      const res = await fetchImpl(url, { ...options, signal: attemptSignal });
      if (res.ok) return res;

      const body = (await res.text()).slice(0, 500);
      lastError = `HTTP ${res.status}: ${body}`;
      retryable = res.status === 408 || res.status === 429 || res.status >= 500;
    } catch (e) {
      if (signal?.aborted) throw e; // Dışarıdan iptal: tekrar deneme.
      lastError = e.message; // Ağ hatası ya da bu denemenin zaman aşımı.
    }

    if (!retryable || attempt === retries) break;
    logger.warn(
      `fal.ai geçici hata, ${delayMs}ms sonra tekrar denenecek (deneme ${attempt + 1}/${retries + 1})`,
      lastError
    );
    await new Promise((resolve) => setTimeout(resolve, delayMs));
  }
  throw new Error(lastError);
}

module.exports = { fetchWithRetry };
