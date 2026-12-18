package com.multistech.vardiyatakip

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.vardiya.widget/update"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgetData" -> {
                    @Suppress("UNCHECKED_CAST")
                    val data = (call.arguments as? Map<String, Map<String, String>>) ?: emptyMap()
                    val prefs = getSharedPreferences("VardiyaWidgetData", Context.MODE_PRIVATE)
                    // Önce eski kayıtları temizle: Dart tarafı her seferinde güncel aralığın tamamını gönderir.
                    // Boş veri (çıkış / hesap silme) gelirse widget'ta eski vardiyalar kalmaz,
                    // geçmiş günlere ait kayıtlar da birikmez.
                    val editor = prefs.edit().clear()

                    for ((dateKey, info) in data) {
                        editor.putString("${dateKey}_vardiya", info["vardiya"])
                        editor.putString("${dateKey}_tur", info["tur"])
                    }
                    editor.apply()

                    val intent = Intent(this, VardiyaWidgetProvider::class.java)
                    intent.action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    val ids = AppWidgetManager.getInstance(this).getAppWidgetIds(ComponentName(this, VardiyaWidgetProvider::class.java))
                    intent.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                    sendBroadcast(intent)

                    result.success(true)
                }
                "openNotificationSettings" -> {
                    try {
                        val intent = Intent().apply {
                            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                                action = android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS
                                putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                action = "android.settings.APP_NOTIFICATION_SETTINGS"
                                putExtra("app_package", packageName)
                                putExtra("app_uid", applicationInfo.uid)
                            }
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ERROR", e.message, null)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}
