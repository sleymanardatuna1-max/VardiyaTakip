package com.multistech.vardiyatakip

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class VardiyaWidgetProvider : AppWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action
        if (action == Intent.ACTION_DATE_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED ||
            action == Intent.ACTION_BOOT_COMPLETED ||
            action == ACTION_MIDNIGHT_UPDATE
        ) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val componentName = ComponentName(context, VardiyaWidgetProvider::class.java)
            val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)
            if (appWidgetIds != null && appWidgetIds.isNotEmpty()) {
                onUpdate(context, appWidgetManager, appWidgetIds)
            }
            scheduleMidnightAlarm(context)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
        scheduleMidnightAlarm(context)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        scheduleMidnightAlarm(context)
    }

    companion object {
        const val ACTION_MIDNIGHT_UPDATE = "com.multistech.vardiyatakip.MIDNIGHT_UPDATE"

        fun scheduleMidnightAlarm(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? android.app.AlarmManager ?: return
            val intent = Intent(context, VardiyaWidgetProvider::class.java).apply {
                action = ACTION_MIDNIGHT_UPDATE
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                1001,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val calendar = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 5)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
            }

            try {
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        android.app.AlarmManager.RTC_WAKEUP,
                        calendar.timeInMillis,
                        pendingIntent
                    )
                } else {
                    alarmManager.set(
                        android.app.AlarmManager.RTC_WAKEUP,
                        calendar.timeInMillis,
                        pendingIntent
                    )
                }
            } catch (e: Exception) {
                // Güvenlik veya kısıtlama istisnası durumunda sessizce geç
            }
        }

        fun updateAppWidget(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int) {
            val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            val bugunStr = sdf.format(Date())

            val prefs = context.getSharedPreferences("VardiyaWidgetData", Context.MODE_PRIVATE)
            
            // Kayıt yoksa (çıkış yapıldı / vardiya ayarlanmadı) "Tatil" yerine "Veri Yok" göster
            val vardiyaText = prefs.getString("${bugunStr}_vardiya", null) ?: "Uygulamayı açın"
            val vardiyaTuru = prefs.getString("${bugunStr}_tur", null) ?: "bos"

            val views = RemoteViews(context.packageName, R.layout.widget_layout)

            // Kısa vardiya adı
            val kisaAd = when {
                vardiyaTuru.contains("bos") -> "⚪ Veri Yok"
                vardiyaTuru.contains("gunduz") -> "☀️ Gündüz"
                vardiyaTuru.contains("aksam") -> "🌇 Akşam"
                vardiyaTuru.contains("gece") -> "🌙 Gece"
                vardiyaTuru.contains("nobet") -> "🏥 Nöbet"
                vardiyaTuru.contains("izin") -> "🏖️ İzin"
                vardiyaTuru.contains("rapor") -> "🩺 Rapor"
                else -> "🌿 Tatil"
            }

            // Renk (hex string → Color)
            val bgColor = when {
                vardiyaTuru.contains("bos") -> android.graphics.Color.parseColor("#424242")
                vardiyaTuru.contains("gunduz") -> android.graphics.Color.parseColor("#FF6B35")
                vardiyaTuru.contains("aksam") -> android.graphics.Color.parseColor("#FF8A65")
                vardiyaTuru.contains("gece") -> android.graphics.Color.parseColor("#1A1A2E")
                vardiyaTuru.contains("nobet") -> android.graphics.Color.parseColor("#5E35B1")
                vardiyaTuru.contains("izin") -> android.graphics.Color.parseColor("#00838F")
                vardiyaTuru.contains("rapor") -> android.graphics.Color.parseColor("#C62828")
                else -> android.graphics.Color.parseColor("#2C3E50")
            }

            views.setInt(R.id.widget_root, "setBackgroundColor", bgColor)
            views.setTextViewText(R.id.widget_shift_type, kisaAd)
            views.setTextViewText(R.id.widget_time_range, vardiyaText)

            // Uygulamayı açan tıklama
            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            val pendingIntent = PendingIntent.getActivity(
                context, 0, launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
