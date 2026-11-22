package com.benimmasalim.benim_masalim

import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Masal haklarının uygulama silinip yeniden yüklenince sıfırlanmaması için cihaz kimliği.
        // ANDROID_ID (SSAID) uygulamaya özeldir: aynı cihazda bu uygulama için yeniden yüklemede
        // değişmez, başka uygulamalar aynı değeri göremez; yalnızca fabrika ayarlarına dönünce değişir.
        // Değer telefonda saklanmaz; sunucu onu gizli bir anahtarla geri döndürülemez bir numaraya
        // çevirir (bkz. backend/functions/identity.js). Reklam kimliği DEĞİLDİR, izin gerektirmez.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "benim_masalim/device")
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
    }
}
