/**
 * App Check zorunluluğu.
 *
 * VARSAYILAN: AÇIK (güvenli). İstekler yalnızca gerçek uygulamamızdan geliyorsa kabul edilir.
 *
 * Geliştirme sırasında, uygulama henüz yayında değilken ve telefonlara debug jetonu
 * tanıtmakla uğraşmamak için `functions/.env` dosyasına şu satırı yazarak kapatılabilir:
 *
 *     APP_CHECK_ENFORCEMENT=off
 *
 * `.env` git'e girmez; yani kapatma yalnızca bu bilgisayardan yapılan deploy'u etkiler ve
 * başka biri (ya da yayın sürümü) deploy ederse koruma kendiliğinden açık olur.
 * Yalnızca tam olarak "off" kapatır; "false", "0", boş ya da yanlış yazılmış her değer
 * korumayı AÇIK bırakır (hata durumunda güvenli taraf).
 *
 * Kapalıyken de kimlik doğrulama (anonim oturum), kullanıcı başına ve günlük genel masal
 * limitleri ile Anthropic harcama limiti geçerlidir.
 */
function appCheckEnforced(env = process.env) {
  return env.APP_CHECK_ENFORCEMENT !== "off";
}

/**
 * Ortam değişkeninden POZİTİF TAM SAYI okur; yoksa, sayı değilse, 0/negatifse ya da
 * ondalıklıysa [fallback] döner (hatalı bir değer sınırı kazara kaldırmasın).
 */
function positiveIntFromEnv(name, fallback, env = process.env) {
  const raw = env[name];
  if (typeof raw !== "string" || !/^[1-9][0-9]*$/.test(raw.trim())) return fallback;
  const n = Number(raw.trim());
  return Number.isSafeInteger(n) ? n : fallback;
}

/**
 * Bir kullanıcının (cihazın) günlük masal hakkı. Varsayılan 5.
 *
 * Geliştirme sırasında (uygulamayı yalnızca sen kullanırken) `functions/.env` dosyasında
 * yükseltilebilir:
 *
 *     DAILY_STORY_LIMIT_PER_USER=1000
 *
 * Tüm uygulama için günlük genel sınır (GLOBAL_DAILY_STORY_LIMIT, 300) bundan bağımsızdır ve
 * her zaman geçerlidir: harcamanın acil freni odur.
 */
function dailyStoryLimitPerUser(env = process.env) {
  return positiveIntFromEnv("DAILY_STORY_LIMIT_PER_USER", 5, env);
}

module.exports = { appCheckEnforced, positiveIntFromEnv, dailyStoryLimitPerUser };
