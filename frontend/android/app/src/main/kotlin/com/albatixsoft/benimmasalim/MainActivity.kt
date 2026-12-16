package com.albatixsoft.benimmasalim

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    /** Kaydetme penceresi açıkken bekleyen istek: sonucu ve kopyalanacak geçici dosya. */
    private class PendingSave(val result: MethodChannel.Result, val source: File)

    private var pendingSave: PendingSave? = null
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Masal haklarının uygulama silinip yeniden yüklenince sıfırlanmaması için cihaz kimliği.
        // ANDROID_ID (SSAID) uygulamaya özeldir: aynı cihazda bu uygulama için yeniden yüklemede
        // değişmez, başka uygulamalar aynı değeri göremez; yalnızca fabrika ayarlarına dönünce değişir.
        // Değer telefonda saklanmaz; sunucu onu gizli bir anahtarla geri döndürülemez bir numaraya
        // çevirir (bkz. backend/functions/identity.js). Reklam kimliği DEĞİLDİR, izin gerektirmez.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "senin_masalin/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "androidId" -> {
                        val id = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                        if (id.isNullOrBlank()) {
                            result.error("UNAVAILABLE", "Cihaz kimliği alınamadı", null)
                        } else {
                            result.success(id)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // Masalın PDF'ini Android'in kendi "Kaydet" penceresiyle (Storage Access Framework) kaydeder:
        // yeri ve adı kullanıcı seçer, uygulama depolama izni istemez, dosya hiçbir yere gönderilmez.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "senin_masalin/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveDocument" -> startSave(
                        result,
                        call.argument<String>("path"),
                        call.argument<String>("fileName"),
                        call.argument<String>("mimeType") ?: "application/pdf",
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun startSave(result: MethodChannel.Result, path: String?, fileName: String?, mimeType: String) {
        if (path.isNullOrBlank() || fileName.isNullOrBlank()) {
            result.error("BAD_ARGS", "Dosya yolu ya da adı eksik", null)
            return
        }
        // Yalnızca uygulamanın kendi geçici klasöründeki dosya kopyalanabilir.
        val source = File(path).canonicalFile
        val cache = cacheDir.canonicalFile
        if (!source.path.startsWith(cache.path + File.separator) || !source.isFile) {
            result.error("BAD_ARGS", "Geçersiz dosya", null)
            return
        }
        if (pendingSave != null) {
            result.error("BUSY", "Kaydetme penceresi zaten açık", null)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        pendingSave = PendingSave(result, source)
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, SAVE_DOCUMENT_REQUEST)
        } catch (e: ActivityNotFoundException) {
            pendingSave = null
            result.error("UNAVAILABLE", "Kaydetme penceresi yok", null)
        }
    }

    @Deprecated("FlutterActivity hâlâ bu yolu kullanıyor")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE_DOCUMENT_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val pending = pendingSave ?: return
        pendingSave = null
        val target = data?.data
        if (resultCode != Activity.RESULT_OK || target == null) {
            pending.result.success(false) // Kullanıcı vazgeçti.
            return
        }
        // Dosya kopyalama ana iş parçacığında yapılmaz (büyük PDF ekranı dondurmasın).
        io.execute {
            try {
                copyTo(pending.source, target)
                main.post { pending.result.success(true) }
            } catch (e: Exception) {
                // Yarım kalan boş dosya kullanıcının klasöründe durmasın.
                try {
                    DocumentsContract.deleteDocument(contentResolver, target)
                } catch (_: Exception) {
                }
                main.post { pending.result.error("WRITE_FAILED", e.javaClass.simpleName, null) }
            }
        }
    }

    private fun copyTo(source: File, target: Uri) {
        val output = contentResolver.openOutputStream(target, "w") ?: error("Hedef açılamadı")
        output.use { out -> source.inputStream().use { it.copyTo(out) } }
    }

    override fun onDestroy() {
        // Pencere açıkken etkinlik kapanırsa Dart tarafı sonsuza dek beklemesin.
        try {
            pendingSave?.result?.success(false)
        } catch (_: Exception) {
        }
        pendingSave = null
        io.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val SAVE_DOCUMENT_REQUEST = 0x4D50
    }
}
